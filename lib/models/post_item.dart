import 'package:flutter/foundation.dart';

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
  final String username;
  final String location;
  final double? latitude;
  final double? longitude;
  final String userAvatarUrl;
  final String postImageUrl;
  final String timeAgo;
  final String caption;
  final bool isVerified;
  bool isLiked;
  bool isSaved;
  int likeCount;

  PostItem({
    required this.id,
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
    this.isSaved = true,
    this.likeCount = 128,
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
        isSaved: true,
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
        isSaved: true,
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
        isSaved: true,
      ),
    ];
  }
}

/// Repository terpusat untuk mengelola postingan Feed Qcumber
/// Menghubungkan form Buat Postingan (CreatePostPage) dengan FeedPage
class PostRepository {
  static final ValueNotifier<List<PostItem>> postsNotifier =
      ValueNotifier<List<PostItem>>(PostItem.getMockPosts());

  /// Menambahkan postingan baru langsung ke paling atas feed
  static void addPost({
    required String imagePath,
    required String caption,
    String? location,
    double? latitude,
    double? longitude,
  }) {
    final currentList = List<PostItem>.from(postsNotifier.value);
    final trimmedLocation = location?.trim() ?? '';
    final resolvedLocation = trimmedLocation.isNotEmpty
        ? trimmedLocation
        : (latitude != null && longitude != null)
            ? '${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}'
            : 'Jakarta, Indonesia';

    final newPost = PostItem(
      id: 'post_${DateTime.now().millisecondsSinceEpoch}',
      username: 'Qcumber',
      location: resolvedLocation,
      latitude: latitude,
      longitude: longitude,
      isVerified: true,
      userAvatarUrl: 'assets/feed/avatar_qcumber.jpg',
      postImageUrl: imagePath,
      timeAgo: 'Baru saja',
      caption: caption.isEmpty ? 'A fresh slice of life #Qcumber' : caption,
      likeCount: 0,
    );
    currentList.insert(0, newPost);
    postsNotifier.value = currentList;
  }
}
