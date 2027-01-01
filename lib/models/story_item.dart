import 'package:flutter/foundation.dart';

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

  /// Menambahkan atau memperbarui cerita pengguna ("Cerita Anda")
  static void addMyStory({
    required String imagePath,
    String username = 'Cerita Anda',
    String avatarUrl = '',
  }) {
    final currentList = List<StoryItem>.from(storiesNotifier.value);

    // Cari apakah sudah ada "Cerita Anda"
    final existingIndex = currentList.indexWhere(
      (item) => item.isMyStory || item.id == 'my_story',
    );

    if (existingIndex != -1) {
      // Tambahkan slide baru ke cerita yang sudah ada
      final existingStory = currentList[existingIndex];
      final updatedSlides = List<String>.from(existingStory.slides)
        ..add(imagePath);
      currentList[existingIndex] = StoryItem(
        id: existingStory.id,
        username: existingStory.username,
        imageUrl: imagePath,
        slides: updatedSlides,
        userAvatarUrl: avatarUrl,
        isMyStory: true,
      );
    } else {
      // Masukkan cerita baru tepat di posisi setelah "Add a Slice" (index 1)
      final newStory = StoryItem(
        id: 'my_story',
        username: username,
        imageUrl: imagePath,
        slides: [imagePath],
        userAvatarUrl: avatarUrl,
        isMyStory: true,
      );
      currentList.insert(1, newStory);
    }

    storiesNotifier.value = currentList;
  }
}
