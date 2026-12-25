import 'package:flutter/foundation.dart';
import '../services/api_service.dart';

/// Model untuk item postingan pada Feed Qcumber
/// Menggunakan pemanggilan aset lokal (Image.asset) sesuai permintaan pengguna
class PostItem {
  final String id;
  final String username;
  final String location;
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
    required this.userAvatarUrl,
    required this.postImageUrl,
    required this.timeAgo,
    required this.caption,
    this.isVerified = false,
    this.isLiked = false,
    this.isSaved = true,
    this.likeCount = 128,
  });

  /// Konversi JSON dari REST API MySQL ke objek PostItem
  factory PostItem.fromJson(Map<String, dynamic> json) {
    final rawLikes = json['like_count'] ?? json['likes_count'] ?? 0;
    final parsedLikes = int.tryParse(rawLikes.toString()) ?? 0;
    final rawLiked = json['is_liked'];
    final isLiked = rawLiked == true || rawLiked == 1 || rawLiked == '1';

    return PostItem(
      id: (json['id'] ?? '').toString(),
      username: (json['username'] ?? json['user_name'] ?? json['name'] ?? 'Qcumber').toString(),
      location: (json['location_name'] ?? json['location'] ?? 'Indonesia').toString(),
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

  /// Mengambil data postingan terbaru dari API MySQL.
  /// Jika API offline / belum dijalankan, tetap mempertahankan data lokal agar UI tidak kosong.
  static Future<void> loadFromApi() async {
    final rawPosts = await ApiService.fetchPosts();
    if (rawPosts != null && rawPosts.isNotEmpty) {
      postsNotifier.value =
          rawPosts.map((json) => PostItem.fromJson(json)).toList();
    }
  }

  /// Menambahkan postingan baru langsung ke paling atas feed dan mengirim ke MySQL
  static void addPost({
    required String imagePath,
    required String caption,
    String? location,
    double? latitude,
    double? longitude,
  }) {
    final effectiveLocation = location ?? 'Jakarta, Indonesia';
    final effectiveCaption =
        caption.isEmpty ? 'A fresh slice of life #Qcumber' : caption;

    final currentList = List<PostItem>.from(postsNotifier.value);
    final newPost = PostItem(
      id: 'post_${DateTime.now().millisecondsSinceEpoch}',
      username: ApiService.currentUserName,
      location: effectiveLocation,
      isVerified: true,
      userAvatarUrl: ApiService.currentUserPhotoUrl,
      postImageUrl: imagePath,
      timeAgo: 'Baru saja',
      caption: effectiveCaption,
      likeCount: 0,
    );
    currentList.insert(0, newPost);
    postsNotifier.value = currentList;

    // Kirim ke backend API MySQL
    ApiService.createPost(
      caption: effectiveCaption,
      imageUrl: imagePath,
      locationName: effectiveLocation,
      latitude: latitude,
      longitude: longitude,
    );
  }
}
