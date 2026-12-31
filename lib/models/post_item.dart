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
  final String location;
  final double? latitude;
  final double? longitude;
  String userAvatarUrl;
  final String postImageUrl;
  final String timeAgo;
  final String caption;
  final bool isVerified;
  bool isLiked;
  bool isSaved;
  int likeCount;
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
  }) {
    return PostItem(
      id: id ?? this.id,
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
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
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
  };

  factory PostItem.fromMap(Map<String, dynamic> map) {
    final loc = PostLocation.fromMap(map);
    return PostItem(
      id: (map['id'] as String?) ?? '',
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
    );
  }
  
  /// Konversi JSON dari REST API MySQL ke objek PostItem
  factory PostItem.fromJson(Map<String, dynamic> json) {
    final rawLikes = json['like_count'] ?? json['likes_count'] ?? 0;
    final parsedLikes = int.tryParse(rawLikes.toString()) ?? 0;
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
    );
  }

  /// 5 Postingan mock dengan gambar asli lokal hasil ekspor Figma
  static List<PostItem> getMockPosts() {
    return [
      PostItem(
        id: 'post_1',
        username: 'thv',
        location: 'Seoul, South Korea',
        latitude: 37.5665,
        longitude: 126.9780,
        isVerified: true,
        userAvatarUrl: 'assets/feed/avatar_thv.png',
        postImageUrl: 'assets/feed/post_thv.png',
        timeAgo: '24 jam yang lalu',
        caption:
            'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua.',
        likeCount: 2540,
        isSaved: false,
      ),
      PostItem(
        id: 'post_2',
        username: 'Shawn',
        location: 'New York, Amerika Serikat',
        latitude: 40.7128,
        longitude: -74.0060,
        isVerified: false,
        userAvatarUrl: 'assets/feed/avatar_shawn.png',
        postImageUrl: 'assets/feed/post_shawn.png',
        timeAgo: '1 hari yang lalu',
        caption:
            'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua.',
        likeCount: 915,
        isSaved: true,
      ),
      PostItem(
        id: 'post_3',
        username: 'Your.Idol',
        location: 'Bali, Indonesia',
        latitude: -8.4095,
        longitude: 115.1889,
        isVerified: true,
        userAvatarUrl: 'assets/feed/avatar_your_idol.png',
        postImageUrl: 'assets/feed/post_bali.png',
        timeAgo: '24 jam yang lalu',
        caption:
            'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua.',
        likeCount: 4210,
        isSaved: true,
      ),
      PostItem(
        id: 'post_4',
        username: 'Peter',
        location: 'Pinewood, Inggris',
        latitude: 51.5480,
        longitude: -0.5335,
        isVerified: true,
        userAvatarUrl: 'assets/feed/avatar_peter.png',
        postImageUrl: 'assets/feed/post_peter.png',
        timeAgo: '30 menit yang lalu',
        caption:
            'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua.',
        likeCount: 380,
        isSaved: false,
      ),
      PostItem(
        id: 'post_5',
        username: 'Mr.Shadow',
        location: 'Amsterdam, Belanda',
        latitude: 52.3676,
        longitude: 4.9041,
        isVerified: false,
        userAvatarUrl: 'assets/feed/avatar_mrshadow.png',
        postImageUrl: 'assets/feed/post_amsterdam.png',
        timeAgo: '5 hari yang lalu',
        caption:
            'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua.',
        likeCount: 1650,
        isSaved: false,
      ),
    ];
  }
}

/// Repository terpusat untuk mengelola postingan Feed Qcumber
/// Menghubungkan form Buat Postingan (CreatePostPage) dengan FeedPage
class PostRepository {
  static final ValueNotifier<List<PostItem>> postsNotifier =
      ValueNotifier<List<PostItem>>(PostItem.getMockPosts());

  static StreamSubscription<List<QueryDocumentSnapshot<Map<String, dynamic>>>>?
      _firestoreSub;
  static List<PostItem> _firestorePosts = [];
  static List<PostItem> _apiOrMockPosts = PostItem.getMockPosts();

  static void _emitMergedPosts() {
    postsNotifier.value = [
      ..._firestorePosts,
      ..._apiOrMockPosts,
    ];
  }

  static String _formatRelativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit yang lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam yang lalu';
    return '${diff.inDays} hari yang lalu';
  }

  /// Mulai mendengarkan postingan real-time dari Cloud Firestore
  static void startFirestoreListener() {
    if (_firestoreSub != null) return;
    try {
      _firestoreSub = PostService.instance.streamPosts().listen(
        (docs) async {
          final uid = AuthService.instance.currentUser?.uid ?? '';
          final likedIds = await PostService.instance
              .fetchLikedPostIds(uid, docs.map((d) => d.id).toList());

          _firestorePosts = docs.map((doc) {
            final d = doc.data();
            DateTime createdAt = DateTime.now();
            final rawTime = d['createdAt'];
            if (rawTime is Timestamp) {
              createdAt = rawTime.toDate();
            }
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
              isLiked: likedIds.contains(doc.id),
              likeCount: ((d['likeCount'] as num?) ?? 0).toInt(),
              isFromFirestore: true,
            );
          }).toList();
          _emitMergedPosts();
        },
        onError: (_) {},
      );
    } catch (_) {}
  }

  /// Mengambil data postingan terbaru dari API MySQL (fallback ke mock Figma).
  static Future<void> loadFromApi() async {
    final rawPosts = await ApiService.fetchPosts();
    if (rawPosts != null && rawPosts.isNotEmpty) {
      _apiOrMockPosts =
          rawPosts.map((json) => PostItem.fromJson(json)).toList();
      _emitMergedPosts();
    }
  }

  /// Mengubah status bookmark/simpan pada postingan dan memberi tahu Feed & Bookmark
  static void toggleSave(String postId) {
    final currentList = List<PostItem>.from(postsNotifier.value);
    for (final p in currentList) {
      if (p.id == postId) {
        p.isSaved = !p.isSaved;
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
    final currentList = List<PostItem>.from(postsNotifier.value);
    bool changed = false;
    for (final p in currentList) {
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
    if (changed) {
      postsNotifier.value = currentList;
    }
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
