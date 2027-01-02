import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/post_item.dart';
import '../theme/qcumber_colors.dart';

/// Halaman penampil foto secara penuh (untuk postingan maupun gambar di chat).
class FullPhotoViewerPage extends StatefulWidget {
  final PostItem? post;
  final String? imageUrl;
  final String? username;
  final String? avatarUrl;
  final String? subtitle;
  final String? caption;
  final String? timeAgo;
  final bool isVerified;

  const FullPhotoViewerPage({
    super.key,
    this.post,
    this.imageUrl,
    this.username,
    this.avatarUrl,
    this.subtitle,
    this.caption,
    this.timeAgo,
    this.isVerified = false,
  });

  static Future<void> _pushViewer(
    BuildContext context,
    FullPhotoViewerPage page,
  ) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black,
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (_, animation, _, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOut,
            ),
            child: child,
          );
        },
      ),
    );
  }

  static Future<void> open(BuildContext context, PostItem post) {
    return _pushViewer(context, FullPhotoViewerPage(post: post));
  }

  static Future<void> openImage(
    BuildContext context, {
    required String imageUrl,
    required String senderName,
    String avatarUrl = '',
    String subtitle = '',
    String caption = '',
    String timeAgo = '',
    bool isVerified = false,
  }) {
    return _pushViewer(
      context,
      FullPhotoViewerPage(
        imageUrl: imageUrl,
        username: senderName,
        avatarUrl: avatarUrl,
        subtitle: subtitle,
        caption: caption,
        timeAgo: timeAgo,
        isVerified: isVerified,
      ),
    );
  }

  @override
  State<FullPhotoViewerPage> createState() => _FullPhotoViewerPageState();
}

class _FullPhotoViewerPageState extends State<FullPhotoViewerPage> {
  final TransformationController _transformController =
      TransformationController();
  bool _showOverlay = true;

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  bool get _isZoomed =>
      _transformController.value.getMaxScaleOnAxis() > 1.05;

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final resolvedImage = post?.postImageUrl ?? widget.imageUrl ?? '';
    final resolvedUsername = post?.username ?? widget.username ?? 'Pengguna';
    final resolvedAvatar = post?.userAvatarUrl ?? widget.avatarUrl ?? '';
    final resolvedSubtitle = post?.displayLocation ?? widget.subtitle ?? '';
    final resolvedCaption = post?.caption ?? widget.caption ?? '';
    final resolvedTimeAgo = post?.timeAgo ?? widget.timeAgo ?? '';
    final resolvedVerified = post?.isVerified ?? widget.isVerified;

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () => setState(() => _showOverlay = !_showOverlay),
        onVerticalDragEnd: (details) {
          if (!_isZoomed && (details.primaryVelocity ?? 0) > 250) {
            Navigator.of(context).pop();
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Foto penuh dengan pinch-to-zoom dan pan
            Center(
              child: InteractiveViewer(
                transformationController: _transformController,
                minScale: 0.8,
                maxScale: 4.0,
                clipBehavior: Clip.none,
                child: _buildFullImage(resolvedImage),
              ),
            ),

            // Header atas (avatar, username, lokasi, tombol tutup)
            if (_showOverlay)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.72),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 10, 20),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white12,
                            ),
                            child: ClipOval(
                              child: _buildAvatarImage(resolvedAvatar),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        resolvedUsername,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.poppins(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    if (resolvedVerified) ...[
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
                                if (resolvedSubtitle.trim().isNotEmpty)
                                  Text(
                                    resolvedSubtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                      fontSize: 11.5,
                                      color: Colors.white70,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Tutup',
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                              size: 26,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // Footer caption & waktu posting
            if (_showOverlay &&
                (resolvedCaption.trim().isNotEmpty ||
                    resolvedTimeAgo.trim().isNotEmpty))
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.78),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 24, 18, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (resolvedCaption.trim().isNotEmpty) ...[
                            Text(
                              resolvedCaption,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                color: Colors.white,
                                height: 1.4,
                              ),
                            ),
                            if (resolvedTimeAgo.trim().isNotEmpty)
                              const SizedBox(height: 4),
                          ],
                          if (resolvedTimeAgo.trim().isNotEmpty)
                            Text(
                              resolvedTimeAgo,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: Colors.white70,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFullImage(String path) {
    final fallback = Container(
      color: Colors.black,
      padding: const EdgeInsets.all(32),
      child: const Icon(
        Icons.broken_image_rounded,
        size: 64,
        color: Colors.white54,
      ),
    );

    if (path.startsWith('data:image/')) {
      try {
        final commaIdx = path.indexOf(',');
        final b64 = commaIdx >= 0 ? path.substring(commaIdx + 1) : path;
        return Image.memory(
          base64Decode(b64),
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => fallback,
        );
      } catch (_) {
        return fallback;
      }
    }

    if (path.startsWith('http://') || path.startsWith('https://')) {
      return Image.network(
        path,
        fit: BoxFit.contain,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        },
        errorBuilder: (_, _, _) => fallback,
      );
    }

    if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => fallback,
      );
    }

    return Image.file(
      File(path),
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => fallback,
    );
  }

  Widget _buildAvatarImage(String path) {
    const fallback = Icon(
      Icons.account_circle,
      size: 36,
      color: Colors.white,
    );

    if (path.startsWith('data:image/')) {
      try {
        final commaIdx = path.indexOf(',');
        final b64 = commaIdx >= 0 ? path.substring(commaIdx + 1) : path;
        return Image.memory(
          base64Decode(b64),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
        );
      } catch (_) {
        return fallback;
      }
    }

    if (path.startsWith('http://') || path.startsWith('https://')) {
      return Image.network(
        path,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      );
    }

    if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      );
    }

    return Image.file(
      File(path),
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
