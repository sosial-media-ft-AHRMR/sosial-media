import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/post_item.dart';
import '../mode_gelap_terang/theme_controller.dart';
import '../theme/qcumber_colors.dart';
import '../widgets/post_card.dart';

/// Halaman Bookmark / Postingan Disimpan Qcumber
/// Konversi presisi 99% dari Desain Figma "Disimpan.png" (402 x 1163)
///
/// Fitur:
/// - Bilah atas dengan tombol kembali (<)
/// - Judul "Bookmark" warna hijau tua (#165540)
/// - Kategori tab "Postingan"
/// - Daftar postingan yang tersimpan dengan kartu berlekuk (PostCard)
class DisimpanPage extends StatefulWidget {
  const DisimpanPage({super.key});

  @override
  State<DisimpanPage> createState() => _DisimpanPageState();
}

class _DisimpanPageState extends State<DisimpanPage> {
  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final titleColor = theme.primaryTextColor;
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F140D) : Colors.white,
      body: Container(
        decoration: BoxDecoration(
          gradient: ThemeController.instance.settingsGradient,
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Bilah Header: Tombol Kembali + Judul Bookmark
              Padding(
                padding: const EdgeInsets.only(left: 16.0, right: 20.0, top: 12.0, bottom: 8.0),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: titleColor,
                        size: 22,
                      ),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      'Bookmark',
                      style: GoogleFonts.poppins(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Kategori Tab: "Postingan"
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Postingan',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: 76,
                      height: 3,
                      decoration: BoxDecoration(
                        color: titleColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 4),

              // 3. Daftar Postingan Tersimpan (sinkron real-time dengan Feed Utama)
              Expanded(
                child: ValueListenableBuilder<List<PostItem>>(
                  valueListenable: PostRepository.postsNotifier,
                  builder: (context, posts, _) {
                    final savedPosts = posts.where((p) => p.isSaved).toList();
                    if (savedPosts.isEmpty) {
                      return Center(
                        child: Text(
                          'Belum ada postingan yang disimpan',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            color: isDark
                                ? theme.secondaryTextColor
                                : QcumberColors.sageText,
                          ),
                        ),
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.only(bottom: 32.0),
                      physics: const BouncingScrollPhysics(),
                      itemCount: savedPosts.length,
                      itemBuilder: (context, index) {
                        final post = savedPosts[index];
                        return PostCard(
                          key: ValueKey(post.id),
                          post: post,
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

