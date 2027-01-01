import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../firebase/notification_service.dart';
import '../firebase/social_service.dart';
import '../mode_gelap_terang/theme_controller.dart';
import '../models/post_item.dart';
import '../pembuatan_feed/post_detail_page.dart';
import '../profil/user_profil_page.dart';
import '../screens/chat_room_screen.dart';
import '../theme/qcumber_colors.dart';

/// Dekorasi latar belakang standar halaman Notifikasi & Aktivitas Anda.
BoxDecoration buildNotificationBackgroundDecoration(bool isDark) {
  return BoxDecoration(
    gradient: isDark
        ? QcumberColors.darkModeGradient
        : const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFCFDEC7),
              Color(0xFFF7FAF5),
              Colors.white,
            ],
            stops: [0.0, 0.22, 0.5],
          ),
  );
}

IconData iconForNotificationType(String type) {
  switch (type) {
    case 'like':
      return Icons.favorite_rounded;
    case 'comment':
      return Icons.chat_bubble_rounded;
    case 'chat':
      return Icons.mark_chat_unread_rounded;
    case 'call':
      return Icons.call_rounded;
    case 'post':
      return Icons.add_photo_alternate_rounded;
    case 'profile':
      return Icons.manage_accounts_rounded;
    case 'report':
      return Icons.report_gmailerrorred_rounded;
    case 'follow':
      return Icons.person_add_alt_1_rounded;
    default:
      return Icons.notifications_active_rounded;
  }
}

String labelForNotificationType(String type) {
  switch (type) {
    case 'like':
      return 'Suka';
    case 'comment':
      return 'Komentar';
    case 'chat':
      return 'Pesan';
    case 'call':
      return 'Panggilan';
    case 'post':
      return 'Postingan';
    case 'profile':
      return 'Profil';
    case 'report':
      return 'Laporan';
    case 'follow':
      return 'Mengikuti';
    default:
      return 'Notifikasi';
  }
}

PostItem? matchPostForNotificationEntry(PushNotificationEntry entry) {
  final posts = PostRepository.postsNotifier.value;
  if (posts.isEmpty) return null;

  final targetId = entry.targetId;
  if (targetId != null && targetId.isNotEmpty) {
    for (final post in posts) {
      if (post.id == targetId) {
        return post;
      }
    }
  }

  if (entry.type == 'like' || entry.type == 'comment' || entry.type == 'post') {
    final lowerText = '${entry.title} ${entry.body}'.toLowerCase();
    for (final post in posts) {
      final uname = post.username.trim().toLowerCase();
      if (uname.isNotEmpty && lowerText.contains(uname)) {
        return post;
      }
    }
  }
  return null;
}

void slideToNotificationTargetPage(BuildContext context, Widget page) {
  Navigator.of(context).push(
    PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final slide = Tween<Offset>(
          begin: const Offset(1.0, 0.0),
          end: Offset.zero,
        ).animate(
          CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          ),
        );
        return SlideTransition(position: slide, child: child);
      },
      transitionDuration: const Duration(milliseconds: 350),
    ),
  );
}

Widget buildNotificationMediaPreview(
  String path, {
  double width = 56,
  double height = 56,
}) {
  Widget fallback() => Container(
        width: width,
        height: height,
        color: const Color(0xFFE2E8F0),
        child: const Icon(Icons.image_outlined, size: 22, color: Colors.grey),
      );
  if (path.startsWith('data:image/')) {
    try {
      final commaIdx = path.indexOf(',');
      final b64 = commaIdx >= 0 ? path.substring(commaIdx + 1) : path;
      final bytes = base64Decode(b64);
      return Image.memory(
        bytes,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      );
    } catch (_) {}
  }
  if (path.startsWith('http')) {
    return Image.network(
      path,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback(),
    );
  }
  if (path.startsWith('assets/')) {
    return Image.asset(
      path,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback(),
    );
  }
  return Image.file(
    File(path),
    width: width,
    height: height,
    fit: BoxFit.cover,
    errorBuilder: (_, _, _) => fallback(),
  );
}

/// Menangani ketukan pada item notifikasi atau riwayat aktivitas lalu membuka detail slide-up.
Future<void> handleNotificationEntryTap(
  BuildContext context,
  PushNotificationEntry entry, {
  required bool isActivity,
}) async {
  if (!isActivity) {
    await NotificationService.instance.markAsRead(entry.id);
  }
  if (!context.mounted) return;

  final hh = entry.receivedAt.hour.toString().padLeft(2, '0');
  final mm = entry.receivedAt.minute.toString().padLeft(2, '0');
  PostItem? matchedPost = matchPostForNotificationEntry(entry);
  final targetId = entry.targetId;
  if (matchedPost == null &&
      targetId != null &&
      targetId.isNotEmpty &&
      (entry.type == 'like' ||
          entry.type == 'comment' ||
          entry.type == 'post')) {
    matchedPost = await NotificationService.instance.findOrFetchPost(targetId);
    if (!context.mounted) return;
  }

  showEntryDetailSlideSheet(
    context,
    entry: entry,
    isActivity: isActivity,
    timeLabel: 'Pukul $hh:$mm',
    matchedPost: matchedPost,
  );
}

/// Slide-up tampilan detail kegiatan ketika item notifikasi/aktivitas diklik.
void showEntryDetailSlideSheet(
  BuildContext context, {
  required PushNotificationEntry entry,
  required bool isActivity,
  required String timeLabel,
  PostItem? matchedPost,
}) {
  final isDark = ThemeController.instance.isDarkMode;
  final sheetBg = isDark ? const Color(0xFF1E2219) : Colors.white;
  final cardBg = isDark ? const Color(0xFF282E21) : const Color(0xFFF3F8F0);
  final primaryText = ThemeController.instance.primaryTextColor;
  final secondaryText = ThemeController.instance.secondaryTextColor;
  final accentGreen =
      isDark ? QcumberColors.limeGreen : QcumberColors.primaryGreen;

  final String? targetId = entry.targetId;
  final String? peerUid = isActivity ? targetId : (entry.actorUid ?? targetId);

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 420),
      reverseDuration: Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    ),
    builder: (ctx) {
      return Container(
        decoration: BoxDecoration(
          color: sheetBg,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(26),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 42,
                  height: 4.5,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF82A86C).withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),

              // Header tipe kegiatan + waktu + tutup
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accentGreen.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          iconForNotificationType(entry.type),
                          size: 15,
                          color: accentGreen,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          labelForNotificationType(entry.type),
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: accentGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    timeLabel,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: secondaryText,
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => Navigator.pop(ctx),
                    child: Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: secondaryText,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Ringkasan pelaku & isi kegiatan
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: QcumberColors.primaryGreen,
                    ),
                    child: Icon(
                      iconForNotificationType(entry.type),
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.title,
                          style: GoogleFonts.poppins(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: primaryText,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          entry.body,
                          style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            color: secondaryText,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // Kartu pratinjau kegiatan
              if (matchedPost != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: accentGreen.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      if (matchedPost.postImageUrl.isNotEmpty) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: buildNotificationMediaPreview(
                            matchedPost.postImageUrl,
                            width: 68,
                            height: 68,
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              matchedPost.username,
                              style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: primaryText,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              matchedPost.caption,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: secondaryText,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${matchedPost.likeCount} suka • ${matchedPost.displayLocation}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                color: accentGreen,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      slideToNotificationTargetPage(
                        context,
                        PostDetailPage(post: matchedPost),
                      );
                    },
                    icon: const Icon(Icons.photo_library_outlined, size: 19),
                    label: Text(
                      'Lihat Postingan',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: QcumberColors.primaryGreen,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ] else if ((entry.type == 'chat' || entry.type == 'call') &&
                  peerUid != null &&
                  peerUid.isNotEmpty) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: accentGreen.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        iconForNotificationType(entry.type),
                        color: accentGreen,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '"${entry.body}"',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                            color: primaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final profile =
                          await SocialService.instance.fetchUserProfile(peerUid);
                      if (!context.mounted) return;
                      slideToNotificationTargetPage(
                        context,
                        ChatRoomScreen(
                          contactName: profile?.name ?? 'Teman',
                          avatarAsset: profile?.photoUrl ?? '',
                          peerUid: peerUid,
                          peerUsername: profile?.username ?? '',
                        ),
                      );
                    },
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: Text(
                      'Buka Ruang Chat',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: QcumberColors.primaryGreen,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ] else if (entry.type == 'follow' &&
                  peerUid != null &&
                  peerUid.isNotEmpty) ...[
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final profile =
                          await SocialService.instance.fetchUserProfile(peerUid);
                      if (!context.mounted || profile == null) return;
                      slideToNotificationTargetPage(
                        context,
                        UserProfilePage(
                          creatorData: profile.toCreatorMap(),
                          showBackButton: true,
                        ),
                      );
                    },
                    icon: const Icon(Icons.person_outline_rounded, size: 19),
                    label: Text(
                      'Lihat Profil',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: QcumberColors.primaryGreen,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ] else ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.verified_outlined,
                        color: accentGreen,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isActivity
                              ? 'Aktivitas Anda tercatat di riwayat Qcumber.'
                              : 'Notifikasi sudah ditandai terbaca.',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: primaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 10),
              Center(
                child: TextButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    if (isActivity) {
                      NotificationService.instance.deleteActivity(entry.id);
                    } else {
                      NotificationService.instance.deleteNotification(entry.id);
                    }
                  },
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: Colors.redAccent,
                  ),
                  label: Text(
                    isActivity ? 'Hapus Aktivitas' : 'Hapus Notifikasi',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: Colors.redAccent,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

void showEntryOptionsSheet(
  BuildContext context,
  PushNotificationEntry entry, {
  required bool isActivity,
}) {
  final isDark = ThemeController.instance.isDarkMode;
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: isDark ? const Color(0xFF25281E) : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF82A86C).withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            if (!isActivity && !entry.isRead)
              ListTile(
                leading: Icon(
                  Icons.done_all_rounded,
                  color: ThemeController.instance.primaryTextColor,
                ),
                title: Text(
                  'Tandai sudah dibaca',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w500,
                    color: ThemeController.instance.primaryTextColor,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  NotificationService.instance.markAsRead(entry.id);
                },
              ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: Colors.redAccent,
              ),
              title: Text(
                isActivity ? 'Hapus aktivitas' : 'Hapus notifikasi',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w500,
                  color: Colors.redAccent,
                ),
              ),
              onTap: () {
                Navigator.pop(ctx);
                if (isActivity) {
                  NotificationService.instance.deleteActivity(entry.id);
                } else {
                  NotificationService.instance.deleteNotification(entry.id);
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isActivity ? 'Aktivitas dihapus' : 'Notifikasi dihapus',
                      style: GoogleFonts.poppins(fontSize: 13),
                    ),
                    backgroundColor: QcumberColors.primaryGreen,
                    duration: const Duration(seconds: 1),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

/// Widget baris untuk satu item notifikasi atau riwayat aktivitas.
class NotificationEntryTile extends StatelessWidget {
  final PushNotificationEntry entry;
  final bool isActivity;

  const NotificationEntryTile({
    super.key,
    required this.entry,
    required this.isActivity,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeController.instance.isDarkMode;
    final hh = entry.receivedAt.hour.toString().padLeft(2, '0');
    final mm = entry.receivedAt.minute.toString().padLeft(2, '0');
    final showUnread = !isActivity && !entry.isRead;
    final unreadBg =
        isDark ? const Color(0xFF34422C) : const Color(0xFFE9F4E4);
    final matchedPost = matchPostForNotificationEntry(entry);

    return Material(
      color: showUnread ? unreadBg : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => handleNotificationEntryTap(
          context,
          entry,
          isActivity: isActivity,
        ),
        onLongPress: () => showEntryOptionsSheet(
          context,
          entry,
          isActivity: isActivity,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 10.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: showUnread
                      ? QcumberColors.primaryGreen
                      : QcumberColors.cucumberGreen,
                ),
                child: Icon(
                  iconForNotificationType(entry.type),
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight:
                            showUnread ? FontWeight.w700 : FontWeight.w500,
                        color: ThemeController.instance.primaryTextColor,
                      ),
                    ),
                    Text(
                      '${entry.body}  •  $hh:$mm',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        color: isDark
                            ? ThemeController.instance.secondaryTextColor
                            : Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              if (showUnread)
                Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.only(left: 8, right: 6),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFF419213),
                  ),
                ),
              if (matchedPost != null && matchedPost.postImageUrl.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: buildNotificationMediaPreview(
                      matchedPost.postImageUrl,
                      width: 42,
                      height: 42,
                    ),
                  ),
                )
              else
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: ThemeController.instance.secondaryTextColor
                      .withValues(alpha: 0.7),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
