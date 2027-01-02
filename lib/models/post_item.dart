import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../firebase/post_service.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

/// Model data lokasi (nama alamat & koordinat opsional) yang kompatibel
/// dengan feed, detail post, chat, maupun fitur sharing.
class PostLocation {
  final String name;
  final double? latitude;
  final double? longitude;

  const PostLocation({
    required this.name,
    this.latitude,
    this.longitude,
  });

  bool get hasCoordinates => latitude != null && longitude != null;

  String get formattedCoordinates => hasCoordinates
      ? '${latitude!.toStringAsFixed(5)}, ${longitude!.toStringAsFixed(5)}'
      : '';

  String get displayLabel {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) return trimmed;
    if (hasCoordinates) return formattedCoordinates;
    return 'Lokasi tidak diketahui';
  }

  /// Tautan OpenStreetMap untuk dibuka di browser atau dibagikan.
  String get shareableMapUrl {
    if (hasCoordinates) {
      return 'https://www.openstreetmap.org/?mlat=$latitude&mlon=$longitude#map=16/$latitude/$longitude';
    }
    return 'https://www.openstreetmap.org/search?query=${Uri.encodeComponent(displayLabel)}';
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
    'location_name': displayLabel,
    if (latitude != null) 'latitude': latitude,
    if (longitude != null) 'longitude': longitude,
  };

  factory PostLocation.fromMap(Map<String, dynamic> map) {
    final rawName =
        (map['location_name'] ?? map['location'] ?? '') as String? ?? '';
    return PostLocation(
      name: rawName,
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
    );
  }
}

/// Model untuk item postingan pada Feed Qcumber
/// Menggunakan pemanggilan aset lokal (Image.asset) sesuai permintaan pengguna
class PostItem {
  final String id;
  final String? ownerUid;
  String username;
  String location;
  double? latitude;
  double? longitude;
  String userAvatarUrl;
  final String postImageUrl;
  final String timeAgo;
  String caption;
  final bool isVerified;
  bool isLiked;
  bool isSaved;
  int likeCount;
  int commentCount;
  int shareCount;
  int saveCount;
  bool disableShare;
  bool disableComments;
  final bool isFromFirestore;

  PostItem({
    required this.id,
    this.ownerUid,
    required this.username,
    required this.location,
    this.latitude,
    this.longitude,
    required this.userAvatarUrl,
    required this.postImageUrl,
    required this.timeAgo,
    required this.caption,
    this.isVerified = false,
    this.isLiked = false,
    this.isSaved = false,
    this.likeCount = 128,
    this.commentCount = 0,
    this.shareCount = 0,
    this.saveCount = 0,
    this.disableShare = false,
    this.disableComments = false,
    this.isFromFirestore = false,
  });

  bool get hasCoordinates => latitude != null && longitude != null;

  String get formattedCoordinates => hasCoordinates
      ? '${latitude!.toStringAsFixed(5)}, ${longitude!.toStringAsFixed(5)}'
      : '';

  String get displayLocation {
    final trimmed = location.trim();
    if (trimmed.isNotEmpty) return trimmed;
    if (hasCoordinates) return formattedCoordinates;
    return 'Indonesia';
  }

  PostLocation get postLocation => PostLocation(
    name: displayLocation,
    latitude: latitude,
    longitude: longitude,
  );

  String get shareableMapUrl => postLocation.shareableMapUrl;

  PostItem copyWith({
    String? id,
    String? ownerUid,
    String? username,
    String? location,
    double? latitude,
    double? longitude,
    String? userAvatarUrl,
    String? postImageUrl,
    String? timeAgo,
    String? caption,
    bool? isVerified,
    bool? isLiked,
    bool? isSaved,
    int? likeCount,
    int? commentCount,
    int? shareCount,
    int? saveCount,
    bool? disableShare,
    bool? disableComments,
    bool? isFromFirestore,
  }) {
    return PostItem(
      id: id ?? this.id,
      ownerUid: ownerUid ?? this.ownerUid,
      username: username ?? this.username,
      location: location ?? this.location,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      userAvatarUrl: userAvatarUrl ?? this.userAvatarUrl,
      postImageUrl: postImageUrl ?? this.postImageUrl,
      timeAgo: timeAgo ?? this.timeAgo,
      caption: caption ?? this.caption,
      isVerified: isVerified ?? this.isVerified,
      isLiked: isLiked ?? this.isLiked,
      isSaved: isSaved ?? this.isSaved,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      shareCount: shareCount ?? this.shareCount,
      saveCount: saveCount ?? this.saveCount,
      disableShare: disableShare ?? this.disableShare,
      disableComments: disableComments ?? this.disableComments,
      isFromFirestore: isFromFirestore ?? this.isFromFirestore,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
    if (ownerUid != null) 'ownerUid': ownerUid,
    'username': username,
    'location': location,
    'location_name': displayLocation,
    if (latitude != null) 'latitude': latitude,
    if (longitude != null) 'longitude': longitude,
    'userAvatarUrl': userAvatarUrl,
    'postImageUrl': postImageUrl,
    'timeAgo': timeAgo,
    'caption': caption,
    'isVerified': isVerified,
    'isLiked': isLiked,
    'isSaved': isSaved,
    'likeCount': likeCount,
    'commentCount': commentCount,
    'shareCount': shareCount,
    'saveCount': saveCount,
    'disableShare': disableShare,
    'disableComments': disableComments,
  };

  factory PostItem.fromMap(Map<String, dynamic> map) {
    final loc = PostLocation.fromMap(map);
    return PostItem(
      id: (map['id'] as String?) ?? '',
      ownerUid: map['ownerUid']?.toString(),
      username: (map['username'] as String?) ?? 'Qcumber',
      location: loc.displayLabel,
      latitude: loc.latitude,
      longitude: loc.longitude,
      userAvatarUrl:
          (map['userAvatarUrl'] as String?) ?? 'assets/feed/avatar_qcumber.jpg',
      postImageUrl:
          (map['postImageUrl'] as String?) ?? 'assets/feed/cake_swan.png',
      timeAgo: (map['timeAgo'] as String?) ?? 'Baru saja',
      caption: (map['caption'] as String?) ?? '',
      isVerified: (map['isVerified'] as bool?) ?? false,
      isLiked: (map['isLiked'] as bool?) ?? false,
      isSaved: (map['isSaved'] as bool?) ?? true,
      likeCount: (map['likeCount'] as num?)?.toInt() ?? 0,
      commentCount: (map['commentCount'] as num?)?.toInt() ?? 0,
      shareCount: (map['shareCount'] as num?)?.toInt() ?? 0,
      saveCount: (map['saveCount'] as num?)?.toInt() ?? 0,
      disableShare: map['disableShare'] == true,
      disableComments: map['disableComments'] == true,
    );
  }
  
  /// Konversi JSON dari REST API MySQL ke objek PostItem
  factory PostItem.fromJson(Map<String, dynamic> json) {
    final rawLikes = json['like_count'] ?? json['likes_count'] ?? 0;
    final parsedLikes = int.tryParse(rawLikes.toString()) ?? 0;
    final rawComments = json['comment_count'] ?? json['comments_count'] ?? 0;
    final parsedComments = int.tryParse(rawComments.toString()) ?? 0;
    final rawShares = json['share_count'] ?? json['shares_count'] ?? 0;
    final parsedShares = int.tryParse(rawShares.toString()) ?? 0;
    final rawSaves = json['save_count'] ?? json['saves_count'] ?? 0;
    final parsedSaves = int.tryParse(rawSaves.toString()) ?? 0;
    final rawLiked = json['is_liked'];
    final isLiked = rawLiked == true || rawLiked == 1 || rawLiked == '1';

    final rawLat = json['latitude'];
    final rawLng = json['longitude'];
    final double? latitude = rawLat is num
        ? rawLat.toDouble()
        : double.tryParse(rawLat?.toString() ?? '');
    final double? longitude = rawLng is num
        ? rawLng.toDouble()
        : double.tryParse(rawLng?.toString() ?? '');

    final rawLocation =
        (json['location_name'] ?? json['location'] ?? '').toString().trim();
    final location = rawLocation.isNotEmpty
        ? rawLocation
        : (latitude != null && longitude != null)
            ? '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}'
            : 'Indonesia';

    return PostItem(
      id: (json['id'] ?? '').toString(),
      ownerUid: json['user_uid']?.toString(),
      username: (json['username'] ?? json['user_name'] ?? json['name'] ?? 'Qcumber').toString(),
      location: location,
      latitude: latitude,
      longitude: longitude,
      userAvatarUrl: (json['user_photo_url'] ??
              json['photo_url'] ??
              json['user_avatar_url'] ??
              'assets/feed/avatar_qcumber.jpg')
          .toString(),
      postImageUrl:
          (json['image_url'] ?? 'assets/feed/post_bali.png').toString(),
      timeAgo: (json['created_at'] ?? 'Baru saja').toString(),
      caption: (json['caption'] ?? '').toString(),
      isVerified: json['is_verified'] == true || json['is_verified'] == 1,
      isLiked: isLiked,
      isSaved: false,
      likeCount: parsedLikes,
      commentCount: parsedComments,
      shareCount: parsedShares,
      saveCount: parsedSaves,
    );
  }

  /// Daftar postingan awal kosong (hanya menampilkan postingan asli dari Firestore/API)
  static List<PostItem> getMockPosts() {
    return const [];
  }
}

/// Repository terpusat untuk mengelola postingan Feed Qcumber
/// Menghubungkan form Buat Postingan (CreatePostPage) dengan FeedPage
class PostRepository {
  static final ValueNotifier<List<PostItem>> postsNotifier =
      ValueNotifier<List<PostItem>>(const []);

  static StreamSubscription<List<QueryDocumentSnapshot<Map<String, dynamic>>>>?
      _firestoreSub;
  static StreamSubscription<dynamic>? _authSub;
  static String? _boundAuthUid;
  static List<PostItem> _firestorePosts = [];
  static List<PostItem> _apiPosts = [];
  static final Map<String, bool> _localSavedOverrides = <String, bool>{};
  static final Map<String, int> _localSaveCountOverrides = <String, int>{};
  static final Map<String, int> _localShareCountOverrides = <String, int>{};
  static final Map<String, int> _localCommentCountOverrides = <String, int>{};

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

  static void _emitMergedPosts() {
    final currentUid = _safeCurrentUid();
    final currentName = _safeCurrentName();
    final currentAvatar = _safeCurrentAvatar();
    final hasFreshName =
        currentName.isNotEmpty && currentName != 'Pengguna Qcumber';

    final merged = [..._firestorePosts, ..._apiPosts];
    if (currentUid.isNotEmpty) {
      for (final p in merged) {
        if (p.ownerUid == currentUid) {
          if (hasFreshName) {
            p.username = currentName;
          }
          if (currentAvatar.isNotEmpty) {
            p.userAvatarUrl = currentAvatar;
          }
        }
      }
    }
    postsNotifier.value = merged;
  }

  static String _formatRelativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit yang lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam yang lalu';
    return '${diff.inDays} hari yang lalu';
  }

  /// Melepas listener Firestore & membersihkan cache postingan saat logout / ganti akun
  static Future<void> resetFirestoreListener() async {
    await _firestoreSub?.cancel();
    _firestoreSub = null;
    _firestorePosts = [];
    _emitMergedPosts();
  }

  /// Konversi dokumen Cloud Firestore ke [PostItem].
  static PostItem fromFirestoreDoc(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    bool isLiked = false,
    bool isSaved = false,
  }) {
    final d = doc.data() ?? const <String, dynamic>{};
    DateTime createdAt = DateTime.now();
    final rawTime = d['createdAt'];
    if (rawTime is Timestamp) {
      createdAt = rawTime.toDate();
    }
    final resolvedSaved = _localSavedOverrides[doc.id] ?? isSaved;
    final remoteCommentCount = ((d['commentCount'] as num?) ?? 0).toInt();
    final remoteShareCount = ((d['shareCount'] as num?) ?? 0).toInt();
    final remoteSaveCount = ((d['saveCount'] as num?) ?? 0).toInt();
    final localCommentOverride = _localCommentCountOverrides[doc.id];
    final localShareOverride = _localShareCountOverrides[doc.id];
    final localSaveOverride = _localSaveCountOverrides[doc.id];

    return PostItem(
      id: doc.id,
      ownerUid: d['ownerUid']?.toString(),
      username: (d['username'] ?? 'Pengguna').toString(),
      location: (d['locationName'] ?? 'Indonesia').toString(),
      latitude: (d['latitude'] as num?)?.toDouble(),
      longitude: (d['longitude'] as num?)?.toDouble(),
      userAvatarUrl: (d['userAvatarUrl'] ?? '').toString(),
      postImageUrl: (d['imageUrl'] ?? '').toString(),
      timeAgo: _formatRelativeTime(createdAt),
      caption: (d['caption'] ?? '').toString(),
      isVerified: true,
      isLiked: isLiked,
      isSaved: resolvedSaved,
      likeCount: ((d['likeCount'] as num?) ?? 0).toInt(),
      commentCount: localCommentOverride != null &&
              localCommentOverride > remoteCommentCount
          ? localCommentOverride
          : remoteCommentCount,
      shareCount: localShareOverride != null &&
              localShareOverride > remoteShareCount
          ? localShareOverride
          : remoteShareCount,
      saveCount: localSaveOverride ?? remoteSaveCount,
      disableShare: d['disableShare'] == true,
      disableComments: d['disableComments'] == true,
      isFromFirestore: true,
    );
  }

  static void _subscribePostsStream() {
    if (_firestoreSub != null) return;
    try {
      _firestoreSub = PostService.instance.streamPosts().listen(
        (docs) async {
          final uid = AuthService.instance.currentUser?.uid ?? '';
          final ids = docs.map((d) => d.id).toList();
          final results = await Future.wait([
            PostService.instance.fetchLikedPostIds(uid, ids),
            PostService.instance.fetchSavedPostIds(uid, ids),
          ]);
          final likedIds = results[0];
          final savedIds = results[1];

          _firestorePosts = docs
              .map((doc) => fromFirestoreDoc(
                    doc,
                    isLiked: likedIds.contains(doc.id),
                    isSaved: savedIds.contains(doc.id),
                  ))
              .toList();
          _emitMergedPosts();
        },
        onError: (_) {},
      );
    } catch (_) {}
  }

  /// Mulai mendengarkan postingan real-time dari Cloud Firestore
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
            _subscribePostsStream();
          }
        });
      }
    } catch (_) {}
    _subscribePostsStream();
  }

  /// Mengambil data postingan terbaru dari API MySQL.
  static Future<void> loadFromApi() async {
    final rawPosts = await ApiService.fetchPosts();
    if (rawPosts != null) {
      _apiPosts = rawPosts.map((json) => PostItem.fromJson(json)).toList();
      _emitMergedPosts();
    }
  }

  /// Mengubah status bookmark/simpan pada postingan dan memberi tahu Feed & Bookmark
  static void toggleSave(String postId) {
    final currentList = List<PostItem>.from(postsNotifier.value);
    bool isFirestorePost = false;
    for (final p in currentList) {
      if (p.id == postId) {
        final nextSaved = !p.isSaved;
        p.isSaved = nextSaved;
        p.saveCount += nextSaved ? 1 : -1;
        if (p.saveCount < 0) p.saveCount = 0;
        _localSavedOverrides[postId] = nextSaved;
        _localSaveCountOverrides[postId] = p.saveCount;
        isFirestorePost = p.isFromFirestore;
        break;
      }
    }
    postsNotifier.value = currentList;
    if (isFirestorePost) {
      unawaited(PostService.instance.toggleSave(postId: postId));
    }
  }

  /// Menambah jumlah bagikan (share) pada postingan dan memberi tahu seluruh tampilan.
  static void incrementShare(String postId) {
    final currentList = List<PostItem>.from(postsNotifier.value);
    bool isFirestorePost = false;
    for (final p in currentList) {
      if (p.id == postId) {
        p.shareCount += 1;
        _localShareCountOverrides[postId] = p.shareCount;
        isFirestorePost = p.isFromFirestore;
        break;
      }
    }
    postsNotifier.value = currentList;
    if (isFirestorePost) {
      unawaited(PostService.instance.incrementShareCount(postId: postId));
    }
  }

  /// Menambah jumlah komentar lokal pada postingan.
  static void incrementCommentLocal(String postId, {int? exactCount}) {
    final currentList = List<PostItem>.from(postsNotifier.value);
    for (final p in currentList) {
      if (p.id == postId) {
        p.commentCount = exactCount ?? (p.commentCount + 1);
        _localCommentCountOverrides[postId] = p.commentCount;
        break;
      }
    }
    postsNotifier.value = currentList;
  }

  /// Perbarui nama & foto pemilik pada semua postingan milik [ownerUid] (atau [oldName])
  static void updateAuthorInfo({
    String? ownerUid,
    String? oldName,
    required String newName,
    String? newAvatarUrl,
  }) {
    bool apply(List<PostItem> list) {
      bool changed = false;
      for (final p in list) {
        final matchesUid =
            ownerUid != null && ownerUid.isNotEmpty && p.ownerUid == ownerUid;
        final matchesOldName =
            oldName != null && oldName.isNotEmpty && p.username == oldName;
        if (matchesUid || matchesOldName) {
          p.username = newName;
          if (newAvatarUrl != null && newAvatarUrl.isNotEmpty) {
            p.userAvatarUrl = newAvatarUrl;
          }
          changed = true;
        }
      }
      return changed;
    }

    final c1 = apply(_firestorePosts);
    final c2 = apply(_apiPosts);
    if (c1 || c2) {
      _emitMergedPosts();
    }
  }

  /// Memperbarui caption, lokasi, dan pengaturan bagikan/komentar pada postingan.
  static Future<void> updatePost({
    required PostItem post,
    required String caption,
    required String location,
    double? latitude,
    double? longitude,
    required bool disableShare,
    required bool disableComments,
  }) async {
    if (post.isFromFirestore) {
      await PostService.instance.updatePost(
        postId: post.id,
        caption: caption,
        location: location,
        latitude: latitude,
        longitude: longitude,
        disableShare: disableShare,
        disableComments: disableComments,
      );
    }

    void applyUpdate(List<PostItem> list) {
      for (var i = 0; i < list.length; i++) {
        if (list[i].id == post.id) {
          list[i] = list[i].copyWith(
            caption: caption,
            location: location,
            latitude: latitude,
            longitude: longitude,
            disableShare: disableShare,
            disableComments: disableComments,
          );
        }
      }
    }

    applyUpdate(_firestorePosts);
    applyUpdate(_apiPosts);
    post.caption = caption;
    post.location = location;
    post.latitude = latitude;
    post.longitude = longitude;
    post.disableShare = disableShare;
    post.disableComments = disableComments;
    _emitMergedPosts();
  }

  /// Menghapus postingan dari Firestore/API serta daftar lokal.
  static Future<void> deletePost(PostItem post) async {
    if (post.isFromFirestore) {
      await PostService.instance.deletePost(post.id);
    } else {
      await ApiService.deletePost(
        postId: post.id,
        userUid: AuthService.instance.currentUser?.uid,
      );
    }

    _firestorePosts.removeWhere((p) => p.id == post.id);
    _apiPosts.removeWhere((p) => p.id == post.id);
    _emitMergedPosts();
  }

  /// Menambahkan postingan baru ke Cloud Firestore (real-time lintas perangkat)
  /// dan tetap mengirim salinan opsional ke MySQL.
  static Future<bool> addPost({
    required String imagePath,
    required String caption,
    String? location,
    double? latitude,
    double? longitude,
  }) async {
    final trimmedLocation = location?.trim() ?? '';
    final resolvedLocation = trimmedLocation.isNotEmpty
        ? trimmedLocation
        : (latitude != null && longitude != null)
            ? '${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}'
            : 'Jakarta, Indonesia';
    final effectiveCaption =
        caption.isEmpty ? 'A fresh slice of life #Qcumber' : caption;

    await PostService.instance.createPost(
      imagePath: imagePath,
      caption: effectiveCaption,
      location: resolvedLocation,
      latitude: latitude,
      longitude: longitude,
    );
    return true;
  }
}
