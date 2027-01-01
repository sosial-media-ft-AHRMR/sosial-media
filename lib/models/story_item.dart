import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../firebase/auth_service.dart';
import '../firebase/story_service.dart';
import '../services/api_service.dart';

/// Model untuk item pada baris Stories ("Slice")
/// Mendukung multi-slide per akun (sesuai Figma Story.png & Story 2.png)
class StoryItem {
  final String id;
  final String username;
  final String imageUrl;
  final List<String> slides;
  final String? userAvatarUrl;
  final bool isVerified;
  final bool isAddSlice;
  final bool isMyStory;

  const StoryItem({
    required this.id,
    required this.username,
    required this.imageUrl,
    this.slides = const [],
    this.userAvatarUrl,
    this.isVerified = false,
    this.isAddSlice = false,
    this.isMyStory = false,
  });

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
  static StreamSubscription<dynamic>? _authSub;
  static String? _boundAuthUid;
  static List<StoryItem> _firestoreStories = [];
  static List<StoryItem> _apiStories = [];
  static List<StoryItem> _localStories = [];

  static void _emitMergedStories() {
    final addCard = StoryItem.getMockStories().first;
    final seenIds = <String>{};
    final merged = <StoryItem>[];

    // Utamakan story milik sendiri di urutan paling depan setelah Add a Slice
    final allSources = [
      ..._firestoreStories,
      ..._localStories,
      ..._apiStories,
    ];
    for (final s in allSources) {
      if (s.isAddSlice || s.id.isEmpty || seenIds.contains(s.id)) continue;
      seenIds.add(s.id);
      merged.add(s);
    }

    merged.sort((a, b) {
      if (a.isMyStory != b.isMyStory) return a.isMyStory ? -1 : 1;
      return 0;
    });

    storiesNotifier.value = [addCard, ...merged];
  }

  static Future<void> resetFirestoreListener() async {
    await _firestoreSub?.cancel();
    _firestoreSub = null;
    _firestoreStories = [];
    _localStories = [];
    _emitMergedStories();
  }

  static void _subscribeStoriesStream() {
    if (_firestoreSub != null) return;
    try {
      _firestoreSub = StoryService.instance.streamActiveStories().listen(
        (docs) {
          final currentUid = AuthService.instance.currentUser?.uid ?? '';
          final grouped = <String, Map<String, dynamic>>{};

          for (final doc in docs) {
            final d = doc.data();
            final ownerUid = (d['ownerUid'] ?? '').toString().trim();
            final imageUrl = (d['imageUrl'] ?? '').toString().trim();
            if (ownerUid.isEmpty || imageUrl.isEmpty) continue;

            final entry = grouped.putIfAbsent(ownerUid, () {
              return <String, dynamic>{
                'username': (d['username'] ?? 'Pengguna')
                    .toString()
                    .replaceFirst(RegExp(r'^@'), ''),
                'userAvatarUrl': (d['userAvatarUrl'] ?? '').toString(),
                'slides': <String>[],
              };
            });
            (entry['slides'] as List<String>).add(imageUrl);
          }

          _firestoreStories = grouped.entries.map((entry) {
            final uid = entry.key;
            final slidesDesc = entry.value['slides'] as List<String>;
            final slidesChronological = slidesDesc.reversed.toList();
            return StoryItem(
              id: uid,
              username: entry.value['username'] as String,
              imageUrl: slidesChronological.last,
              slides: slidesChronological,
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

    final myUid = ApiService.currentUserUid;
    final remoteStories = <StoryItem>[];
    for (final row in rows) {
      final uid = (row['user_uid'] ?? '').toString().trim();
      if (uid.isEmpty || _seedUids.contains(uid)) continue;

      final slidesRaw = row['slides'] is List ? row['slides'] as List : const [];
      final slideUrls = slidesRaw
          .whereType<Map>()
          .map((s) => (s['image_url'] ?? '').toString().trim())
          .where((url) => url.isNotEmpty)
          .toList();
      final cover = (row['cover_image_url'] ?? '').toString().trim();
      if (slideUrls.isEmpty && cover.isEmpty) continue;

      remoteStories.add(
        StoryItem(
          id: uid,
          username: (row['username'] ?? row['user_name'] ?? 'Pengguna')
              .toString()
              .replaceFirst(RegExp(r'^@'), ''),
          imageUrl: cover.isNotEmpty ? cover : slideUrls.first,
          slides: slideUrls.isNotEmpty ? slideUrls : [cover],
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
        username: ApiService.currentUserName,
        avatarUrl: ApiService.currentUserPhotoUrl,
      );
      unawaited(ApiService.createStory(imagePath: imagePath, caption: caption));
    }
  }

  /// Menambahkan atau memperbarui cerita pengguna lokal ("Cerita Anda").
  static void addMyStory({
    required String imagePath,
    String username = 'Cerita Anda',
    String avatarUrl = '',
  }) {
    final existingIndex = _localStories.indexWhere(
      (item) => item.isMyStory || item.id == 'my_story',
    );

    if (existingIndex != -1) {
      final existingStory = _localStories[existingIndex];
      final updatedSlides = List<String>.from(existingStory.slides)
        ..add(imagePath);
      _localStories[existingIndex] = StoryItem(
        id: existingStory.id,
        username: existingStory.username,
        imageUrl: imagePath,
        slides: updatedSlides,
        userAvatarUrl: avatarUrl,
        isMyStory: true,
      );
    } else {
      _localStories.insert(
        0,
        StoryItem(
          id: AuthService.instance.currentUser?.uid ?? 'my_story',
          username: username,
          imageUrl: imagePath,
          slides: [imagePath],
          userAvatarUrl: avatarUrl,
          isMyStory: true,
        ),
      );
    }

    _emitMergedStories();
  }
}
