import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../firebase/auth_service.dart';
import '../firebase/social_service.dart';
import '../firebase/story_service.dart';
import '../services/api_service.dart';
import 'post_item.dart';

/// Model untuk item pada baris Stories ("Slice")
/// Mendukung multi-slide per akun (sesuai Figma Story.png & Story 2.png)
class StoryItem {
  final String id;
  final String username;
  final String imageUrl;
  final List<String> slides;
  final List<String> slideIds;
  final List<DateTime?> slideCreatedAt;
  final List<DateTime?> slideExpiresAt;
  final String? userAvatarUrl;
  final bool isVerified;
  final bool isAddSlice;
  final bool isMyStory;

  const StoryItem({
    required this.id,
    required this.username,
    required this.imageUrl,
    this.slides = const [],
    this.slideIds = const [],
    this.slideCreatedAt = const [],
    this.slideExpiresAt = const [],
    this.userAvatarUrl,
    this.isVerified = false,
    this.isAddSlice = false,
    this.isMyStory = false,
  });

  StoryItem copyWith({
    String? id,
    String? username,
    String? imageUrl,
    List<String>? slides,
    List<String>? slideIds,
    List<DateTime?>? slideCreatedAt,
    List<DateTime?>? slideExpiresAt,
    String? userAvatarUrl,
    bool? isVerified,
    bool? isAddSlice,
    bool? isMyStory,
  }) {
    return StoryItem(
      id: id ?? this.id,
      username: username ?? this.username,
      imageUrl: imageUrl ?? this.imageUrl,
      slides: slides ?? this.slides,
      slideIds: slideIds ?? this.slideIds,
      slideCreatedAt: slideCreatedAt ?? this.slideCreatedAt,
      slideExpiresAt: slideExpiresAt ?? this.slideExpiresAt,
      userAvatarUrl: userAvatarUrl ?? this.userAvatarUrl,
      isVerified: isVerified ?? this.isVerified,
      isAddSlice: isAddSlice ?? this.isAddSlice,
      isMyStory: isMyStory ?? this.isMyStory,
    );
  }

  /// Format waktu relatif posting story dalam bahasa Indonesia (mis. "10 jam yang lalu").
  static String formatRelativeTime(DateTime dt, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final diff = current.difference(dt);
    if (diff.isNegative || diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit yang lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam yang lalu';
    return '${diff.inDays} hari yang lalu';
  }

  /// Mengembalikan teks waktu posting untuk slide tertentu jika tersedia.
  String? slideTimeAgo(int index, {DateTime? now}) {
    DateTime? created;
    if (index >= 0 && index < slideCreatedAt.length) {
      created = slideCreatedAt[index];
    }
    if (created == null && index >= 0 && index < slideExpiresAt.length) {
      created = slideExpiresAt[index]?.subtract(const Duration(hours: 24));
    }
    if (created == null) return null;
    return formatRelativeTime(created, now: now);
  }

  /// Mengembalikan daftar slide foto story, jika kosong maka menggunakan imageUrl utama
  List<String> get effectiveSlides {
    if (slides.isNotEmpty) return slides;
    if (imageUrl.isNotEmpty) return [imageUrl];
    return ['assets/feed/story_your_idol.png'];
  }

  /// Daftar awal bar Slice: hanya menampilkan tombol "Add a Slice" (tanpa akun mock)
  static List<StoryItem> getMockStories() {
    return const [
      StoryItem(
        id: 'slice_add',
        username: 'Add a Slice',
        imageUrl: '',
        isAddSlice: true,
      ),
    ];
  }
}

/// Repository terpusat untuk mengelola cerita aktif dalam aplikasi
/// Menghubungkan pembuatan cerita (Story Anda) dengan tampilan feed utama
class StoryRepository {
  static final ValueNotifier<List<StoryItem>> storiesNotifier =
      ValueNotifier<List<StoryItem>>(StoryItem.getMockStories());

  static const Set<String> _seedUids = {
    'uid_thv',
    'uid_shawn',
    'uid_your_idol',
    'uid_peter',
    'uid_mrshadow',
    'uid_alexumber',
  };

  static StreamSubscription<List<QueryDocumentSnapshot<Map<String, dynamic>>>>?
      _firestoreSub;
  static StreamSubscription<List<AppUserProfile>>? _usersSub;
  static StreamSubscription<dynamic>? _authSub;
  static Timer? _expiryTimer;
  static String? _boundAuthUid;
  static bool _postsListenerAdded = false;
  static List<StoryItem> _firestoreStories = [];
  static List<StoryItem> _apiStories = [];
  static List<StoryItem> _localStories = [];
  static Map<String, AppUserProfile> _userProfilesByUid = {};

  static String _safeCurrentUid() {
    try {
      final uid = AuthService.instance.currentUser?.uid ?? '';
      if (uid.isNotEmpty) return uid;
    } catch (_) {}
    return ApiService.currentUserUid;
  }

  static String _safeCurrentName() {
    final apiName = ApiService.currentUserName.trim();
    if (apiName.isNotEmpty && apiName != 'Pengguna Qcumber') {
      return apiName;
    }
    try {
      final name = AuthService.instance.currentUser?.displayName?.trim() ?? '';
      if (name.isNotEmpty) return name;
    } catch (_) {}
    return apiName;
  }

  static String _safeCurrentAvatar() {
    final apiAvatar = ApiService.currentUserPhotoUrl.trim();
    if (apiAvatar.isNotEmpty) return apiAvatar;
    try {
      final url = AuthService.instance.currentUser?.photoURL?.trim() ?? '';
      if (url.isNotEmpty) return url;
    } catch (_) {}
    return '';
  }

  static void _pruneExpiredSlides(List<StoryItem> list, DateTime now) {
    for (var i = list.length - 1; i >= 0; i--) {
      final item = list[i];
      if (item.slideExpiresAt.isEmpty) continue;

      final slides = item.effectiveSlides;
      final keptSlides = <String>[];
      final keptIds = <String>[];
      final keptCreatedAt = <DateTime?>[];
      final keptExpiries = <DateTime?>[];

      for (var sIdx = 0; sIdx < slides.length; sIdx++) {
        final exp =
            sIdx < item.slideExpiresAt.length ? item.slideExpiresAt[sIdx] : null;
        if (exp != null && !exp.isAfter(now)) {
          continue;
        }
        keptSlides.add(slides[sIdx]);
        if (sIdx < item.slideIds.length) {
          keptIds.add(item.slideIds[sIdx]);
        }
        if (sIdx < item.slideCreatedAt.length) {
          keptCreatedAt.add(item.slideCreatedAt[sIdx]);
        }
        keptExpiries.add(exp);
      }

      if (keptSlides.isEmpty) {
        list.removeAt(i);
      } else if (keptSlides.length != slides.length) {
        list[i] = item.copyWith(
          imageUrl: keptSlides.last,
          slides: keptSlides,
          slideIds: keptIds,
          slideCreatedAt: keptCreatedAt,
          slideExpiresAt: keptExpiries,
        );
      }
    }
  }

  static void _scheduleNextExpiryTimer(List<StoryItem> activeStories, DateTime now) {
    _expiryTimer?.cancel();
    _expiryTimer = null;

    DateTime? soonest;
    for (final story in activeStories) {
      for (final exp in story.slideExpiresAt) {
        if (exp == null || !exp.isAfter(now)) continue;
        if (soonest == null || exp.isBefore(soonest)) {
          soonest = exp;
        }
      }
    }
    if (soonest == null) return;

    final delay = soonest.difference(now) + const Duration(milliseconds: 500);
    _expiryTimer = Timer(delay, () {
      unawaited(StoryService.instance.purgeExpiredOwnStories());
      _emitMergedStories();
    });
  }

  static void _emitMergedStories() {
    final now = DateTime.now();
    _pruneExpiredSlides(_firestoreStories, now);
    _pruneExpiredSlides(_localStories, now);
    _pruneExpiredSlides(_apiStories, now);

    final addCard = StoryItem.getMockStories().first;
    final currentUid = _safeCurrentUid();
    final currentName = _safeCurrentName();
    final currentAvatar = _safeCurrentAvatar();
    final seenIds = <String>{};
    final merged = <StoryItem>[];

    final allSources = [
      ..._firestoreStories,
      ..._localStories,
      ..._apiStories,
    ];
    for (final raw in allSources) {
      if (raw.isAddSlice || raw.id.isEmpty || seenIds.contains(raw.id)) continue;
      seenIds.add(raw.id);

      final isMine = raw.isMyStory ||
          (currentUid.isNotEmpty && raw.id == currentUid);
      final liveProfile = _userProfilesByUid[raw.id];
      final liveAvatar = liveProfile?.photoUrl.trim() ?? '';
      final liveName = liveProfile?.name.trim() ?? '';

      String postFallbackAvatar = '';
      for (final p in PostRepository.postsNotifier.value) {
        if (p.ownerUid == raw.id && p.userAvatarUrl.trim().isNotEmpty) {
          postFallbackAvatar = p.userAvatarUrl.trim();
          break;
        }
      }

      var item = raw.copyWith(isMyStory: isMine);
      if (isMine) {
        final hasFreshName =
            currentName.isNotEmpty && currentName != 'Pengguna Qcumber';
        final resolvedName = hasFreshName
            ? currentName
            : (liveName.isNotEmpty
                ? liveName
                : ((item.username.trim().isEmpty ||
                        item.username == 'Cerita Anda')
                    ? currentName
                    : item.username));
        final existingAvatar = (item.userAvatarUrl ?? '').trim();
        final resolvedAvatar = currentAvatar.isNotEmpty
            ? currentAvatar
            : (liveAvatar.isNotEmpty
                ? liveAvatar
                : (existingAvatar.isNotEmpty
                    ? existingAvatar
                    : postFallbackAvatar));
        item = item.copyWith(
          username: resolvedName,
          userAvatarUrl: resolvedAvatar,
        );
      } else {
        final existingAvatar = (item.userAvatarUrl ?? '').trim();
        final resolvedAvatar = liveAvatar.isNotEmpty
            ? liveAvatar
            : (existingAvatar.isNotEmpty
                ? existingAvatar
                : postFallbackAvatar);
        final resolvedName =
            (item.username.trim().isEmpty || item.username == 'Pengguna') &&
                    liveName.isNotEmpty
                ? liveName
                : (liveName.isNotEmpty ? liveName : item.username);
        item = item.copyWith(
          username: resolvedName,
          userAvatarUrl: resolvedAvatar,
        );
      }
      merged.add(item);
    }

    merged.sort((a, b) {
      if (a.isMyStory != b.isMyStory) return a.isMyStory ? -1 : 1;
      return 0;
    });

    _scheduleNextExpiryTimer(merged, now);

    // Jika akun login sudah memiliki story, tampilkan langsung di posisi pertama
    // (menggantikan kartu "+ Add a Slice"). Jika belum punya, tampilkan "+ Add a Slice".
    final hasMyStory = merged.any((s) => s.isMyStory);
    storiesNotifier.value = hasMyStory ? merged : [addCard, ...merged];
  }

  static Future<void> resetFirestoreListener() async {
    _expiryTimer?.cancel();
    _expiryTimer = null;
    await _firestoreSub?.cancel();
    _firestoreSub = null;
    await _usersSub?.cancel();
    _usersSub = null;
    _firestoreStories = [];
    _localStories = [];
    _userProfilesByUid = {};
    _emitMergedStories();
  }

  static void _onPostsUpdated() {
    if (_firestoreStories.isEmpty &&
        _localStories.isEmpty &&
        _apiStories.isEmpty) {
      return;
    }
    _emitMergedStories();
  }

  static void _subscribeStoriesStream() {
    if (!_postsListenerAdded) {
      _postsListenerAdded = true;
      PostRepository.postsNotifier.addListener(_onPostsUpdated);
    }

    if (_usersSub == null) {
      try {
        _usersSub = SocialService.instance.streamAllUsers().listen(
          (users) {
            _userProfilesByUid = {
              for (final u in users)
                if (u.uid.isNotEmpty) u.uid: u,
            };
            if (_firestoreStories.isNotEmpty ||
                _localStories.isNotEmpty ||
                _apiStories.isNotEmpty) {
              _emitMergedStories();
            }
          },
          onError: (_) {},
        );
      } catch (_) {}
    }

    if (_firestoreSub != null) return;
    try {
      _firestoreSub = StoryService.instance.streamActiveStories().listen(
        (docs) {
          final currentUid = _safeCurrentUid();
          final grouped = <String, Map<String, dynamic>>{};

          for (final doc in docs) {
            final d = doc.data();
            final ownerUid = (d['ownerUid'] ?? '').toString().trim();
            final imageUrl = (d['imageUrl'] ?? '').toString().trim();
            if (ownerUid.isEmpty || imageUrl.isEmpty) continue;

            final avatarUrl = (d['userAvatarUrl'] ?? '').toString().trim();
            final createdAt = StoryService.resolveCreatedAt(d);
            final expiry = StoryService.resolveExpiry(d);
            final entry = grouped.putIfAbsent(ownerUid, () {
              return <String, dynamic>{
                'username': (d['username'] ?? 'Pengguna')
                    .toString()
                    .replaceFirst(RegExp(r'^@'), ''),
                'userAvatarUrl': avatarUrl,
                'slides': <String>[],
                'slideIds': <String>[],
                'slideCreatedAt': <DateTime?>[],
                'slideExpiresAt': <DateTime?>[],
              };
            });
            if ((entry['userAvatarUrl'] as String).isEmpty &&
                avatarUrl.isNotEmpty) {
              entry['userAvatarUrl'] = avatarUrl;
            }
            (entry['slides'] as List<String>).add(imageUrl);
            (entry['slideIds'] as List<String>).add(doc.id);
            (entry['slideCreatedAt'] as List<DateTime?>).add(createdAt);
            (entry['slideExpiresAt'] as List<DateTime?>).add(expiry);
          }

          _firestoreStories = grouped.entries.map((entry) {
            final uid = entry.key;
            final slidesDesc = entry.value['slides'] as List<String>;
            final slideIdsDesc = entry.value['slideIds'] as List<String>;
            final createdDesc =
                entry.value['slideCreatedAt'] as List<DateTime?>;
            final expiresDesc = entry.value['slideExpiresAt'] as List<DateTime?>;
            final slidesChronological = slidesDesc.reversed.toList();
            final slideIdsChronological = slideIdsDesc.reversed.toList();
            final createdChronological = createdDesc.reversed.toList();
            final expiresChronological = expiresDesc.reversed.toList();
            return StoryItem(
              id: uid,
              username: entry.value['username'] as String,
              imageUrl: slidesChronological.last,
              slides: slidesChronological,
              slideIds: slideIdsChronological,
              slideCreatedAt: createdChronological,
              slideExpiresAt: expiresChronological,
              userAvatarUrl: entry.value['userAvatarUrl'] as String,
              isVerified: true,
              isMyStory: currentUid.isNotEmpty && uid == currentUid,
            );
          }).toList();

          _emitMergedStories();
        },
        onError: (_) {},
      );
    } catch (_) {}
  }

  /// Mulai mendengarkan stories real-time dari Cloud Firestore.
  static void startFirestoreListener() {
    try {
      if (_authSub == null) {
        _boundAuthUid = AuthService.instance.currentUser?.uid;
        _authSub = AuthService.instance.authStateChanges.listen((user) async {
          final nextUid = user?.uid;
          if (_boundAuthUid == nextUid) return;
          _boundAuthUid = nextUid;
          await resetFirestoreListener();
          if (nextUid != null) {
            _subscribeStoriesStream();
          }
        });
      }
    } catch (_) {}
    _subscribeStoriesStream();
  }

  /// Mengambil daftar story aktif dari MySQL API dan menggabungkannya dengan Firestore/lokal.
  static Future<void> loadFromApi() async {
    final rows = await ApiService.fetchStories();
    if (rows == null) return;

    final myUid = _safeCurrentUid();
    final now = DateTime.now();
    final remoteStories = <StoryItem>[];
    for (final row in rows) {
      final uid = (row['user_uid'] ?? '').toString().trim();
      if (uid.isEmpty || _seedUids.contains(uid)) continue;

      final slidesRaw = row['slides'] is List ? row['slides'] as List : const [];
      final slideUrls = <String>[];
      final slideCreated = <DateTime?>[];
      final slideExpiries = <DateTime?>[];
      for (final s in slidesRaw.whereType<Map>()) {
        final url = (s['image_url'] ?? '').toString().trim();
        if (url.isEmpty) continue;

        final rawExp = s['expires_at']?.toString();
        final rawCreated = s['created_at']?.toString();
        final parsedCreated = (rawCreated != null && rawCreated.isNotEmpty)
            ? DateTime.tryParse(rawCreated)
            : null;
        final expiry = (rawExp != null && rawExp.isNotEmpty
                ? DateTime.tryParse(rawExp)
                : null) ??
            parsedCreated?.add(const Duration(hours: 24));
        if (expiry != null && !expiry.isAfter(now)) continue;

        slideUrls.add(url);
        slideCreated.add(
          parsedCreated ?? expiry?.subtract(const Duration(hours: 24)),
        );
        slideExpiries.add(expiry);
      }

      final cover = (row['cover_image_url'] ?? '').toString().trim();
      if (slideUrls.isEmpty && cover.isEmpty) continue;
      if (slidesRaw.isNotEmpty && slideUrls.isEmpty) continue;

      remoteStories.add(
        StoryItem(
          id: uid,
          username: (row['username'] ?? row['user_name'] ?? 'Pengguna')
              .toString()
              .replaceFirst(RegExp(r'^@'), ''),
          imageUrl: slideUrls.isNotEmpty ? slideUrls.last : cover,
          slides: slideUrls.isNotEmpty ? slideUrls : [cover],
          slideCreatedAt: slideCreated,
          slideExpiresAt: slideExpiries,
          userAvatarUrl: row['user_photo_url']?.toString(),
          isMyStory: myUid.isNotEmpty && uid == myUid,
        ),
      );
    }

    _apiStories = remoteStories;
    _emitMergedStories();
  }

  /// Menambahkan story baru ke Cloud Firestore (real-time lintas perangkat) + MySQL.
  static Future<void> addStory({
    required String imagePath,
    String caption = '',
  }) async {
    try {
      await StoryService.instance.createStory(
        imagePath: imagePath,
        caption: caption,
      );
    } on FirebaseException catch (_) {
      // Fallback aman bila rules Firestore belum dipublikasikan atau sedang offline
      addMyStory(
        imagePath: imagePath,
        username: _safeCurrentName(),
        avatarUrl: _safeCurrentAvatar(),
      );
      unawaited(ApiService.createStory(imagePath: imagePath, caption: caption));
    }
  }

  /// Menghapus satu slide story milik pengguna saat ini (Firestore & cache lokal).
  static Future<void> deleteStorySlide({
    required String storyId,
    String? slideDocId,
    required int slideIndex,
  }) async {
    if (slideDocId != null && slideDocId.trim().isNotEmpty) {
      await StoryService.instance.deleteStory(slideDocId);
    }

    void removeFromList(List<StoryItem> list) {
      final idx = list.indexWhere((item) => item.id == storyId || item.isMyStory);
      if (idx == -1) return;
      final item = list[idx];
      final updatedSlides = List<String>.from(item.effectiveSlides);
      final updatedIds = List<String>.from(item.slideIds);
      final updatedCreatedAt = List<DateTime?>.from(item.slideCreatedAt);
      final updatedExpiries = List<DateTime?>.from(item.slideExpiresAt);
      if (slideIndex >= 0 && slideIndex < updatedSlides.length) {
        updatedSlides.removeAt(slideIndex);
      }
      if (slideIndex >= 0 && slideIndex < updatedIds.length) {
        updatedIds.removeAt(slideIndex);
      }
      if (slideIndex >= 0 && slideIndex < updatedCreatedAt.length) {
        updatedCreatedAt.removeAt(slideIndex);
      }
      if (slideIndex >= 0 && slideIndex < updatedExpiries.length) {
        updatedExpiries.removeAt(slideIndex);
      }
      if (updatedSlides.isEmpty) {
        list.removeAt(idx);
      } else {
        list[idx] = item.copyWith(
          imageUrl: updatedSlides.last,
          slides: updatedSlides,
          slideIds: updatedIds,
          slideCreatedAt: updatedCreatedAt,
          slideExpiresAt: updatedExpiries,
        );
      }
    }

    removeFromList(_firestoreStories);
    removeFromList(_localStories);
    removeFromList(_apiStories);
    _emitMergedStories();
  }

  /// Memperbarui nama & foto profil pemilik pada seluruh story aktif di memori.
  static void updateAuthorInfo({
    String? ownerUid,
    String? oldName,
    required String newName,
    String? newAvatarUrl,
  }) {
    void updateList(List<StoryItem> list) {
      for (var i = 0; i < list.length; i++) {
        final item = list[i];
        final matchesUid =
            ownerUid != null && ownerUid.isNotEmpty && item.id == ownerUid;
        final matchesOldName =
            oldName != null && oldName.isNotEmpty && item.username == oldName;
        if (item.isMyStory || matchesUid || matchesOldName) {
          list[i] = item.copyWith(
            username: newName,
            userAvatarUrl: (newAvatarUrl != null && newAvatarUrl.isNotEmpty)
                ? newAvatarUrl
                : item.userAvatarUrl,
          );
        }
      }
    }

    updateList(_firestoreStories);
    updateList(_localStories);
    updateList(_apiStories);
    _emitMergedStories();
  }

  /// Menambahkan atau memperbarui cerita pengguna lokal ("Cerita Anda").
  static void addMyStory({
    required String imagePath,
    String username = '',
    String avatarUrl = '',
    DateTime? createdAt,
    DateTime? expiresAt,
  }) {
    final resolvedName = username.trim().isNotEmpty
        ? username.trim()
        : (_safeCurrentName().isNotEmpty ? _safeCurrentName() : 'Cerita Anda');
    final resolvedAvatar =
        avatarUrl.trim().isNotEmpty ? avatarUrl.trim() : _safeCurrentAvatar();
    final resolvedCreated = createdAt ??
        expiresAt?.subtract(const Duration(hours: 24)) ??
        DateTime.now();
    final resolvedExpiry =
        expiresAt ?? resolvedCreated.add(const Duration(hours: 24));
    final existingIndex = _localStories.indexWhere(
      (item) => item.isMyStory || item.id == 'my_story',
    );

    if (existingIndex != -1) {
      final existingStory = _localStories[existingIndex];
      final updatedSlides = List<String>.from(existingStory.slides)
        ..add(imagePath);
      final updatedIds = List<String>.from(existingStory.slideIds)..add('');
      final updatedCreated =
          List<DateTime?>.from(existingStory.slideCreatedAt)
            ..add(resolvedCreated);
      final updatedExpiries =
          List<DateTime?>.from(existingStory.slideExpiresAt)
            ..add(resolvedExpiry);
      _localStories[existingIndex] = existingStory.copyWith(
        username: resolvedName,
        imageUrl: imagePath,
        slides: updatedSlides,
        slideIds: updatedIds,
        slideCreatedAt: updatedCreated,
        slideExpiresAt: updatedExpiries,
        userAvatarUrl: resolvedAvatar,
        isMyStory: true,
      );
    } else {
      final myUid = _safeCurrentUid();
      _localStories.insert(
        0,
        StoryItem(
          id: myUid.isNotEmpty ? myUid : 'my_story',
          username: resolvedName,
          imageUrl: imagePath,
          slides: [imagePath],
          slideIds: const [''],
          slideCreatedAt: [resolvedCreated],
          slideExpiresAt: [resolvedExpiry],
          userAvatarUrl: resolvedAvatar,
          isMyStory: true,
        ),
      );
    }

    _emitMergedStories();
  }
}
