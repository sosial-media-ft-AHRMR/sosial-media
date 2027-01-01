import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/story_item.dart';
import '../mode_gelap_terang/theme_controller.dart';
import '../theme/qcumber_colors.dart';

/// Widget bar horizontal untuk menampilkan Stories ("Slice")
/// Sesuai 99% dengan feed_preview.png:
/// - Kartu "Add a Slice" dengan border solid hijau tua (#165540) dan latar sage lembut (#DEEBCE)
/// - Kartu cerita pengguna berukuran 68x86 px dengan border gradien linear 180° (#165540 -> #C7E39F)
/// - Overview kartu menampilkan foto profil pengunggah (bukan isi slide story)
class SliceStoryBar extends StatelessWidget {
  final List<StoryItem> stories;
  final VoidCallback? onAddSlice;
  final ValueChanged<StoryItem>? onStoryTap;

  const SliceStoryBar({
    super.key,
    required this.stories,
    this.onAddSlice,
    this.onStoryTap,
  });

  @override
  Widget build(BuildContext context) {
    final visibleStories = stories.isEmpty
        ? const [
            StoryItem(
              id: 'slice_add',
              username: 'Add a Slice',
              imageUrl: '',
              isAddSlice: true,
            ),
          ]
        : stories;
    return SizedBox(
      height: 122,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: visibleStories.length,
        separatorBuilder: (context, index) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final story = visibleStories[index];
          return _buildStoryItem(context, story);
        },
      ),
    );
  }

  Widget _buildStoryItem(BuildContext context, StoryItem story) {
    return GestureDetector(
      onTap: () {
        if (story.isAddSlice) {
          onAddSlice?.call();
        } else {
          onStoryTap?.call(story);
        }
      },
      child: SizedBox(
        width: 68,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            story.isAddSlice
                ? _buildAddSliceCard()
                : _buildUserStoryCard(story),
            const SizedBox(height: 7),
            Text(
              story.username,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: ThemeController.instance.primaryTextColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Kartu "Add a Slice" sesuai 99% feed_preview.png
  Widget _buildAddSliceCard() {
    return Container(
      width: 68,
      height: 86,
      decoration: BoxDecoration(
        color: const Color(0xFFDEEBCE),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: QcumberColors.primaryGreen,
          width: 2.0,
        ),
      ),
      child: const Center(
        child: Icon(
          Icons.add_rounded,
          size: 34,
          color: QcumberColors.primaryGreen,
        ),
      ),
    );
  }

  /// Kartu cerita pengguna dengan border gradien linear 180° (#165540 -> #C7E39F).
  /// Menampilkan foto profil pengunggah story di overview beranda.
  Widget _buildUserStoryCard(StoryItem story) {
    final avatarPath = (story.userAvatarUrl ?? '').trim();
    final card = Container(
      width: 68,
      height: 86,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: QcumberColors.storyBorderGradient,
      ),
      padding: const EdgeInsets.all(2.6),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: _buildProfileOverviewImage(avatarPath),
      ),
    );

    if (!story.isMyStory || onAddSlice == null) {
      return card;
    }

    return SizedBox(
      width: 68,
      height: 86,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          card,
          Positioned(
            right: -3,
            bottom: -3,
            child: GestureDetector(
              onTap: onAddSlice,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: QcumberColors.primaryGreen,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white,
                    width: 2,
                  ),
                ),
                child: const Icon(
                  Icons.add_rounded,
                  size: 14,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileOverviewImage(String path) {
    final fallback = Container(
      color: const Color(0xFFDEEBCE),
      alignment: Alignment.center,
      child: const Icon(
        Icons.person_rounded,
        color: QcumberColors.primaryGreen,
        size: 32,
      ),
    );
    if (path.isEmpty) {
      return fallback;
    }

    if (path.startsWith('data:image/')) {
      try {
        final commaIdx = path.indexOf(',');
        final b64 = commaIdx >= 0 ? path.substring(commaIdx + 1) : path;
        return Image.memory(
          base64Decode(b64),
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => fallback,
        );
      } catch (_) {
        return fallback;
      }
    }

    if (path.startsWith('http://') || path.startsWith('https://')) {
      return Image.network(
        path,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    }

    if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    }

    return Image.file(
      File(path),
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => fallback,
    );
  }
}
