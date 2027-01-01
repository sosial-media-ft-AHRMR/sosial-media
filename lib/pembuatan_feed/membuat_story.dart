import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../mode_gelap_terang/theme_controller.dart';
import '../models/story_item.dart';
import '../services/api_service.dart';
import '../widgets/user_avatar_image.dart';

/// Halaman Pratinjau Cerita (Story) Sesuai 100% dengan Figma New Post.png
/// Fitur:
/// - Pratinjau foto layar penuh (Foto kue angsa Figma atau foto yang dipilih)
/// - Tombol kembali (<) di pojok kiri atas
/// - Bilah aksi bawah dengan tombol "Batalkan" dan tombol "cerita anda" lengkap dengan avatar pengguna
class StoryPreviewPage extends StatefulWidget {
  final String imagePath;
  final String userAvatarUrl;

  const StoryPreviewPage({
    super.key,
    this.imagePath = 'assets/feed/cake_swan.png',
    this.userAvatarUrl = '',
  });

  @override
  State<StoryPreviewPage> createState() => _StoryPreviewPageState();
}

class _StoryPreviewPageState extends State<StoryPreviewPage> {
  bool _isSubmitting = false;

  Future<void> _submitStory() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);

    try {
      await StoryRepository.addStory(imagePath: widget.imagePath);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cerita Anda berhasil dibagikan!'),
          backgroundColor: Color(0xFF165540),
          duration: Duration(seconds: 2),
        ),
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membagikan cerita: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final Color barBg = isDark ? const Color(0xFF181E15) : Colors.white;
    final Color cancelBg = theme.softSurfaceColor;
    final Color fgColor = theme.primaryTextColor;
    final effectiveAvatar = widget.userAvatarUrl.trim().isNotEmpty
        ? widget.userAvatarUrl.trim()
        : ApiService.currentUserPhotoUrl;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 1. Tampilan Foto Cerita Layar Penuh (Mendukung Aset & File Kamera/Galeri)
          Positioned.fill(
            child: _buildPreviewImage(widget.imagePath),
          ),

          // 2. Tombol Kembali (<) di Kiri Atas
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            left: 18,
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: cancelBg.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: fgColor,
                  size: 18,
                ),
              ),
            ),
          ),

          // 3. Bilah Navigasi Bawah (Batalkan & Cerita Anda)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.of(context).padding.bottom + 14,
              ),
              decoration: BoxDecoration(
                color: barBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: Row(
                children: [
                  // Tombol "Batalkan"
                  Expanded(
                    child: SizedBox(
                      height: 42,
                      child: ElevatedButton(
                        onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: cancelBg,
                          foregroundColor: fgColor,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(22),
                          ),
                        ),
                        child: Text(
                          'Batalkan',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),

                  // Tombol "cerita anda" dengan Avatar Pengguna
                  Expanded(
                    child: SizedBox(
                      height: 42,
                      child: ElevatedButton(
                        onPressed: _isSubmitting ? null : _submitStory,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFBBD3B1),
                          foregroundColor: const Color(0xFF165540),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(22),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_isSubmitting)
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(0xFF165540),
                                ),
                              )
                            else
                              UserAvatarImage(
                                imageUrl: effectiveAvatar,
                                size: 24,
                              ),
                            const SizedBox(width: 8),
                            Text(
                              _isSubmitting ? 'Mengunggah...' : 'cerita anda',
                              style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewImage(String path) {
    if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          color: const Color(0xFF2B3A2C),
          child: const Center(
            child: Icon(
              Icons.broken_image_rounded,
              size: 64,
              color: Colors.white54,
            ),
          ),
        ),
      );
    } else {
      return Image.file(
        File(path),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          color: const Color(0xFF2B3A2C),
          child: const Center(
            child: Icon(
              Icons.broken_image_rounded,
              size: 64,
              color: Colors.white54,
            ),
          ),
        ),
      );
    }
  }
}
