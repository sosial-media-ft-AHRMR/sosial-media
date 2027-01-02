import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../firebase/notification_service.dart';
import '../firebase/post_service.dart';
import '../models/post_item.dart';
import '../mode_gelap_terang/theme_controller.dart';
import '../services/api_service.dart';
import '../theme/qcumber_colors.dart';
import 'full_photo_viewer_page.dart';
import 'location_picker_page.dart';
import 'popups/post_options_sheet.dart';
import 'popups/share_bottom_sheet.dart';

/// Clipper presisi 100% sesuai lekukan Figma Feed.png & feed_preview.png
/// Bagian bawah kiri dipotong dengan lekukan halus S-curve (lebar 168px, tinggi 44px)
/// sehingga 4 ikon interaksi duduk dengan sangat lapang dan presisi
class NotchedPhotoClipper extends CustomClipper<Path> {
  final double cornerRadius;
  final double notchWidth;
  final double notchHeight;
  final double transitionWidth;

  const NotchedPhotoClipper({
    this.cornerRadius = 22.0,
    this.notchWidth = 152.0,
    this.notchHeight = 37.0,
    this.transitionWidth = 47.0,
  });

  @override
  Path getClip(Size size) {
    final path = Path();
    final w = size.width;
    final h = size.height;

    // 1. Sudut kiri atas melengkung
    path.moveTo(0, cornerRadius);
    path.quadraticBezierTo(0, 0, cornerRadius, 0);

    // 2. Garis atas lurus ke kanan
    path.lineTo(w - cornerRadius, 0);
    path.quadraticBezierTo(w, 0, w, cornerRadius);

    // 3. Garis kanan lurus ke bawah
    path.lineTo(w, h - cornerRadius);
    path.quadraticBezierTo(w, h, w - cornerRadius, h);

    // 4. Garis bawah sisi kanan ke titik awal transisi lengkungan
    final xStart = notchWidth + transitionWidth;
    path.lineTo(xStart, h);

    // 5. Lekukan S-curve mulus ("melengkung" sesuai Figma)
    final cOffset = transitionWidth * 0.45;
    path.cubicTo(
      xStart - cOffset,
      h,
      notchWidth + cOffset,
      h - notchHeight,
      notchWidth,
      h - notchHeight,
    );

    // 6. Garis horizontal ("lurus") di atas 4 ikon ke arah kiri
    path.lineTo(cornerRadius, h - notchHeight);

    // 7. Sudut kiri notch melengkung menyatu ke sisi kiri foto
    path.quadraticBezierTo(
      0,
      h - notchHeight,
      0,
      h - notchHeight - cornerRadius,
    );

    // 8. Menutup path ke titik awal
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => true;
}

/// Widget kartu postingan Feed individual
/// Sesuai 99% dengan Figma feed_preview.png:
/// - Potongan foto NotchedPhotoClipper dengan 4 ikon interaksi di lekukan bawah kiri
/// - Waktu postingan warna #536947 dan teks caption dengan toggle "...more" #82A86C
/// - Mendukung foto aset lokal maupun file kamera/galeri pengguna
class PostCard extends StatefulWidget {
  final PostItem post;
  final VoidCallback? onProfileTap;
  final VoidCallback? onCommentTap;
  final VoidCallback? onShareTap;
  final VoidCallback? onMenuTap;

  const PostCard({
    super.key,
    required this.post,
    this.onProfileTap,
    this.onCommentTap,
    this.onShareTap,
    this.onMenuTap,
  });

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final post = widget.post;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 10.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Gambar Postingan dengan Lekukan Notch Sesuai feed_preview.png
          SizedBox(
            width: double.infinity,
            height: 240,
            child: Stack(
              children: [
                // Gambar Utama yang dipotong menggunakan NotchedPhotoClipper
                // Ketuk area foto untuk melihat versi penuh (full image viewer)
                Positioned.fill(
                  child: ClipPath(
                    clipper: const NotchedPhotoClipper(),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => FullPhotoViewerPage.open(context, post),
                      child: _buildPostImage(post.postImageUrl),
                    ),
                  ),
                ),

                // Gradien Halus di bagian atas foto agar teks putih terbaca jelas
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 64,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.45),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Header Overlay: Avatar, Username, Badge Verified, Lokasi, Kebab Menu
                Positioned(
                  top: 12,
                  left: 14,
                  right: 14,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Avatar bulat 34x34 (ketuk untuk membuka profil)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (widget.onProfileTap != null) {
                            widget.onProfileTap!();
                          } else {
                            navigateToPostAuthorProfile(context, post);
                          }
                        },
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.black26,
                          ),
                          child: ClipOval(
                            child: _buildAvatarImage(post.userAvatarUrl),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Username dan Lokasi
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                if (widget.onProfileTap != null) {
                                  widget.onProfileTap!();
                                } else {
                                  navigateToPostAuthorProfile(context, post);
                                }
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      post.username,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                        shadows: const [
                                          Shadow(
                                            offset: Offset(0, 1),
                                            blurRadius: 3,
                                            color: Colors.black54,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (post.isVerified) ...[
                                    const SizedBox(width: 5),
                                    Container(
                                      width: 14,
                                      height: 14,
                                      decoration: const BoxDecoration(
                                        color: QcumberColors.cucumberGreen,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Center(
                                        child: Icon(
                                          Icons.check,
                                          size: 10,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                LocationPickerPage.openViewer(
                                  context,
                                  latitude: post.latitude,
                                  longitude: post.longitude,
                                  locationName: post.displayLocation,
                                );
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      post.displayLocation,
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w400,
                                        color: Colors.white.withValues(alpha: 0.95),
                                        decoration: TextDecoration.underline,
                                        decorationColor: Colors.white.withValues(alpha: 0.7),
                                        shadows: const [
                                          Shadow(
                                            offset: Offset(0, 1),
                                            blurRadius: 3,
                                            color: Colors.black54,
                                          ),
                                        ],
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Menu Kebab (Titik 3 vertikal)
                      GestureDetector(
                        onTap: () {
                          if (widget.onMenuTap != null) {
                            widget.onMenuTap!();
                          } else {
                            showPostOptionsSheet(context, post);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          child: const Icon(
                            Icons.more_vert_rounded,
                            color: Colors.white,
                            size: 22,
                            shadows: [
                              Shadow(
                                offset: Offset(0, 1),
                                blurRadius: 3,
                                color: Colors.black54,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. Baris 4 Ikon Aksi (Like, Comment, Share, Bookmark) di Dalam Notch
                // Ditempatkan presisi di ruang potongan putih kiri bawah
                Positioned(
                  left: 13,
                  bottom: 5,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Like Icon (❤️)
                      GestureDetector(
                        onTap: () async {
                          final nextLiked = !post.isLiked;
                          setState(() {
                            post.isLiked = nextLiked;
                            post.likeCount += nextLiked ? 1 : -1;
                            if (post.likeCount < 0) post.likeCount = 0;
                          });
                          if (post.isFromFirestore) {
                            try {
                              await PostService.instance.toggleLike(
                                postId: post.id,
                                ownerUid: post.ownerUid,
                                postCaption: post.caption,
                              );
                            } catch (_) {}
                          } else {
                            ApiService.toggleLike(postId: post.id);
                            if (nextLiked) {
                              NotificationService.instance.recordActivity(
                                title: 'Anda menyukai postingan',
                                body: 'Menyukai postingan dari ${post.username}.',
                                type: 'like',
                                targetId: post.id,
                              );
                            }
                          }
                        },
                        child: AnimatedScale(
                          duration: const Duration(milliseconds: 150),
                          scale: post.isLiked ? 1.15 : 1.0,
                          child: post.isLiked
                              ? const Icon(
                                  Icons.favorite_rounded,
                                  color: Color(0xFFE53935),
                                  size: 26,
                                )
                              : Image.asset(
                                  'assets/feed/icon_heart.png',
                                  height: 25,
                                  fit: BoxFit.contain,
                                  filterQuality: FilterQuality.high,
                                ),
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Comment Icon (💬)
                      GestureDetector(
                        onTap: () {
                          if (widget.onCommentTap != null) {
                            widget.onCommentTap!();
                          } else if (post.disableComments) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Komentar ditutup oleh pemilik postingan',
                                ),
                                backgroundColor: QcumberColors.primaryGreen,
                                duration: Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                        child: Opacity(
                          opacity: post.disableComments ? 0.45 : 1.0,
                          child: Image.asset(
                            'assets/feed/icon_comment.png',
                            height: 25,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Share Icon (✈️)
                      GestureDetector(
                        onTap: () {
                          if (post.disableShare) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Pemilik postingan menonaktifkan fitur bagikan',
                                ),
                                backgroundColor: QcumberColors.primaryGreen,
                                duration: Duration(seconds: 2),
                              ),
                            );
                            return;
                          }
                          if (widget.onShareTap != null) {
                            widget.onShareTap!();
                          } else {
                            showShareBottomSheet(
                              context,
                              postAuthor: post.username,
                              postUrl: 'https://qcumber.app/post/${post.id}',
                              onShared: () => _handleShared(post),
                            );
                          }
                        },
                        child: Opacity(
                          opacity: post.disableShare ? 0.35 : 1.0,
                          child: Image.asset(
                            'assets/feed/icon_share.png',
                            height: 25,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Bookmark Icon (🔖)
                      GestureDetector(
                        onTap: () {
                          final inRepo = PostRepository.postsNotifier.value
                              .any((p) => p.id == post.id);
                          setState(() {
                            if (inRepo) {
                              PostRepository.toggleSave(post.id);
                            } else {
                              post.isSaved = !post.isSaved;
                              post.saveCount += post.isSaved ? 1 : -1;
                              if (post.saveCount < 0) post.saveCount = 0;
                            }
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                post.isSaved
                                    ? 'Postingan disimpan ke Bookmark'
                                    : 'Dihapus dari Bookmark',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  color: Colors.white,
                                ),
                              ),
                              duration: const Duration(seconds: 1),
                              backgroundColor: QcumberColors.primaryGreen,
                            ),
                          );
                        },
                        child: Image.asset(
                          post.isSaved
                              ? 'assets/feed/icon_bookmark_active.png'
                              : 'assets/feed/icon_bookmark.png',
                          height: 25,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ],
                  ),
                ),

                // 3. Jumlah Suka, Komentar, Bagikan, & Disimpan
                // Berada di samping ikon bookmark dan masih di dalam area foto
                Positioned(
                  left: 190,
                  right: 10,
                  bottom: 7,
                  child: IgnorePointer(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.48),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.18),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildPhotoCountStat(
                                icon: post.isLiked
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                iconColor: post.isLiked
                                    ? const Color(0xFFFF5A5F)
                                    : Colors.white,
                                count: post.likeCount,
                              ),
                              const SizedBox(width: 8),
                              _buildPhotoCountStat(
                                icon: Icons.chat_bubble_outline_rounded,
                                iconColor: Colors.white,
                                count: post.commentCount,
                              ),
                              const SizedBox(width: 8),
                              _buildPhotoCountStat(
                                icon: Icons.send_rounded,
                                iconColor: Colors.white,
                                count: post.shareCount,
                              ),
                              const SizedBox(width: 8),
                              _buildPhotoCountStat(
                                icon: post.isSaved
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                iconColor: post.isSaved
                                    ? const Color(0xFFC7E39F)
                                    : Colors.white,
                                count: post.saveCount,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // 3. Waktu Postingan (misal: "24 jam yang lalu") - Warna #536947
          Text(
            post.timeAgo,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: ThemeController.instance.isDarkMode
                  ? ThemeController.instance.secondaryTextColor
                  : QcumberColors.sageText,
            ),
          ),

          const SizedBox(height: 4),

          // 4. Caption dengan teks warna #536947 dan toggle "...more" warna #82A86C
          _buildCaptionSection(post),
        ],
      ),
    );
  }

  void _handleShared(PostItem post) {
    final inRepo =
        PostRepository.postsNotifier.value.any((p) => p.id == post.id);
    if (inRepo) {
      PostRepository.incrementShare(post.id);
    } else if (mounted) {
      setState(() {
        post.shareCount += 1;
      });
    }
  }

  String _formatCompactCount(int count) {
    if (count < 0) return '0';
    if (count < 1000) return '$count';
    if (count < 1000000) {
      final value = count / 1000;
      final str = value.toStringAsFixed(value >= 10 || count % 1000 == 0 ? 0 : 1);
      return '${str}K';
    }
    final value = count / 1000000;
    return '${value.toStringAsFixed(1)}M';
  }

  Widget _buildPhotoCountStat({
    required IconData icon,
    required Color iconColor,
    required int count,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: iconColor),
        const SizedBox(width: 3),
        Text(
          _formatCompactCount(count),
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Colors.white,
            height: 1.0,
          ),
        ),
      ],
    );
  }

  Widget _buildPostImage(String path) {
    if (path.startsWith('data:image/')) {
      try {
        final commaIdx = path.indexOf(',');
        final b64 = commaIdx >= 0 ? path.substring(commaIdx + 1) : path;
        final bytes = base64Decode(b64);
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => Container(
            color: const Color(0xFFE2E8F0),
            child: const Center(
              child: Icon(
                Icons.broken_image_rounded,
                size: 48,
                color: Colors.grey,
              ),
            ),
          ),
        );
      } catch (_) {}
    }
    if (path.startsWith('http')) {
      return Image.network(
        path,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          color: const Color(0xFFE2E8F0),
          child: const Center(
            child: Icon(
              Icons.broken_image_rounded,
              size: 48,
              color: Colors.grey,
            ),
          ),
        ),
      );
    } else if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          color: const Color(0xFFE2E8F0),
          child: const Center(
            child: Icon(
              Icons.broken_image_rounded,
              size: 48,
              color: Colors.grey,
            ),
          ),
        ),
      );
    } else {
      return Image.file(
        File(path),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          color: const Color(0xFFE2E8F0),
          child: const Center(
            child: Icon(
              Icons.broken_image_rounded,
              size: 48,
              color: Colors.grey,
            ),
          ),
        ),
      );
    }
  }

  Widget _buildAvatarImage(String path) {
    if (path.startsWith('data:image/')) {
      try {
        final commaIdx = path.indexOf(',');
        final b64 = commaIdx >= 0 ? path.substring(commaIdx + 1) : path;
        final bytes = base64Decode(b64);
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              const Icon(Icons.account_circle, size: 34, color: Colors.white),
        );
      } catch (_) {}
    }
    if (path.startsWith('http')) {
      return Image.network(
        path,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            const Icon(Icons.account_circle, size: 34, color: Colors.white),
      );
    } else if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            const Icon(Icons.account_circle, size: 34, color: Colors.white),
      );
    } else {
      return Image.file(
        File(path),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            const Icon(Icons.account_circle, size: 34, color: Colors.white),
      );
    }
  }

  /// Caption postingan dengan toggle "...more"
  Widget _buildCaptionSection(PostItem post) {
    final String caption = post.caption;
    final bool canExpand = caption.length > 70;
    final String shortText = canExpand
        ? '${caption.substring(0, 68)}...'
        : caption;
    final String displayText = _isExpanded ? caption : shortText;

    return GestureDetector(
      onTap: canExpand
          ? () {
              setState(() {
                _isExpanded = !_isExpanded;
              });
            }
          : null,
      child: RichText(
        text: TextSpan(
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: ThemeController.instance.isDarkMode
                ? ThemeController.instance.primaryTextColor
                : QcumberColors.sageText,
            height: 1.35,
          ),
          children: [
            TextSpan(text: displayText),
            if (canExpand)
              TextSpan(
                text: _isExpanded ? '  sembunyikan' : ' ...more',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: QcumberColors.cucumberGreen,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
