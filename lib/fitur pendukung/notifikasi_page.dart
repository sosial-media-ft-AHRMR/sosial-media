import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../firebase/auth_service.dart';
import '../firebase/notification_service.dart';
import '../mode_gelap_terang/theme_controller.dart';
import '../models/post_item.dart';
import '../pembuatan_feed/post_detail_page.dart';
import '../profil/user_profil_page.dart';
import '../screens/chat_room_screen.dart';
import '../theme/qcumber_colors.dart';

/// Model item notifikasi internal halaman Notifikasi
class _NotificationItemData {
  final String username;
  final String avatarUrl;
  final String actionText;
  final String timeAgo;
  final String? postThumbnailUrl;
  final bool isFollowAction;
  bool isFollowing;

  _NotificationItemData({
    required this.username,
    required this.avatarUrl,
    required this.actionText,
    required this.timeAgo,
    this.postThumbnailUrl,
    this.isFollowAction = false,
    this.isFollowing = false,
  });
}

/// Halaman Riwayat Notifikasi Qcumber
/// Konversi presisi 99% dari Desain Figma "Notifikasi.png" (402 x 1163)
///
/// Fitur:
/// - Bilah header dengan tombol kembali (<) dan judul "Notifikasi"
/// - Pengelompokan bagian waktu: "Hari ini", "Kemarin", "7 hari terakhir", "30 hari terakhir"
/// - Item notifikasi lengkap dengan avatar, pesan interaksi, timestamp, dan
///   thumbnail postingan atau tombol aksi "Ikuti" yang interaktif
class NotifikasiPage extends StatefulWidget {
  const NotifikasiPage({super.key});

  @override
  State<NotifikasiPage> createState() => _NotifikasiPageState();
}

class _NotifikasiPageState extends State<NotifikasiPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;
  Timer? _entranceTimer;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _entranceTimer = Timer(const Duration(milliseconds: 60), () {
        if (mounted) {
          _entranceController.forward();
        }
      });
    });
  }

  @override
  void dispose() {
    _entranceTimer?.cancel();
    _entranceController.dispose();
    super.dispose();
  }
  // Data notifikasi sesuai tampilan Figma Notifikasi.png
  final List<_NotificationItemData> _todayNotifications = [
    _NotificationItemData(
      username: 'Your.Idol',
      avatarUrl: 'assets/feed/avatar_your_idol.png',
      actionText: 'Menyukai postingan anda',
      timeAgo: '2 jam yang lalu',
      postThumbnailUrl: 'assets/feed/post_bali.png',
    ),
    _NotificationItemData(
      username: 'thv',
      avatarUrl: 'assets/feed/avatar_thv.png',
      actionText: 'Menambah postingan baru.',
      timeAgo: '23 jam yang lalu',
      postThumbnailUrl: 'assets/feed/post_thv.png',
    ),
  ];

  final List<_NotificationItemData> _yesterdayNotifications = [
    _NotificationItemData(
      username: 'Shawn',
      avatarUrl: 'assets/feed/avatar_shawn.png',
      actionText: 'Menambah postingan baru.',
      timeAgo: '1 hari yang lalu',
      postThumbnailUrl: 'assets/feed/post_shawn.png',
    ),
    _NotificationItemData(
      username: 'Shawn',
      avatarUrl: 'assets/feed/avatar_shawn.png',
      actionText: 'Menyukai postingan anda.',
      timeAgo: '1 hari yang lalu',
      postThumbnailUrl: 'assets/feed/post_peter.png',
    ),
    _NotificationItemData(
      username: 'mr.shadow',
      avatarUrl: 'assets/feed/avatar_mrshadow.png',
      actionText: 'Menyukai postingan anda.',
      timeAgo: '1 hari yang lalu',
      postThumbnailUrl: 'assets/feed/post_bali.png',
    ),
  ];

  final List<_NotificationItemData> _last7DaysNotifications = [
    _NotificationItemData(
      username: 'mr.shadow',
      avatarUrl: 'assets/feed/avatar_mrshadow.png',
      actionText: 'Menambah postingan baru.',
      timeAgo: '5 hari yang lalu',
      postThumbnailUrl: 'assets/feed/post_thv.png',
    ),
    _NotificationItemData(
      username: 'Peter',
      avatarUrl: 'assets/feed/avatar_peter.png',
      actionText: 'Mulai mengikuti anda.',
      timeAgo: '6 hari yang lalu',
      isFollowAction: true,
      isFollowing: false,
    ),
    _NotificationItemData(
      username: 'Rangga',
      avatarUrl: 'assets/feed/story_rangga.png',
      actionText: 'Mulai mengikuti anda.',
      timeAgo: '23 jam yang lalu',
      isFollowAction: true,
      isFollowing: false,
    ),
  ];

  final List<_NotificationItemData> _last30DaysNotifications = [
    _NotificationItemData(
      username: 'thv',
      avatarUrl: 'assets/feed/avatar_thv.png',
      actionText: 'Mulai mengikuti anda.',
      timeAgo: '25 hari yang lalu',
      isFollowAction: true,
      isFollowing: false,
    ),
    _NotificationItemData(
      username: 'Your.Idol',
      avatarUrl: 'assets/feed/avatar_your_idol.png',
      actionText: 'Mulai mengikuti anda.',
      timeAgo: '28 hari yang lalu',
      isFollowAction: true,
      isFollowing: false,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeController.instance.isDarkMode;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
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
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Bilah Header: Tombol Kembali + Judul Notifikasi
              Padding(
                padding: const EdgeInsets.only(left: 16.0, right: 20.0, top: 12.0, bottom: 12.0),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: ThemeController.instance.primaryTextColor,
                        size: 22,
                      ),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      'Notifikasi',
                      style: GoogleFonts.poppins(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: ThemeController.instance.primaryTextColor,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: Icon(
                        Icons.notifications_active_outlined,
                        color: ThemeController.instance.primaryTextColor,
                        size: 22,
                      ),
                      tooltip: 'Lihat FCM Token',
                      onPressed: _showFcmTokenDialog,
                    ),
                  ],
                ),
              ),

              // 2. Daftar Notifikasi Scrollable (selaras per akun login)
              Expanded(
                child: ListenableBuilder(
                  listenable: NotificationService.instance,
                  builder: (context, _) {
                    final user = AuthService.instance.currentUser;
                    final isLoggedIn = user != null;
                    final allItems =
                        NotificationService.instance.incomingNotifications;
                    final fcmItems =
                        allItems.where((n) => n.type == 'fcm').toList();
                    final activityItems =
                        allItems.where((n) => n.type != 'fcm').toList();
                    final unreadCount =
                        NotificationService.instance.unreadCount;

                    return AnimatedBuilder(
                      animation: _entranceController,
                      builder: (context, listChild) {
                        final slideValue = CurvedAnimation(
                          parent: _entranceController,
                          curve: Curves.easeOutCubic,
                        ).value;
                        final fadeValue = CurvedAnimation(
                          parent: _entranceController,
                          curve: Curves.easeOut,
                        ).value;
                        return Opacity(
                          opacity: fadeValue,
                          child: Transform.translate(
                            offset: Offset(28.0 * (1.0 - slideValue), 0),
                            child: listChild,
                          ),
                        );
                      },
                      child: ListView(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18.0, vertical: 8.0),
                        physics: const BouncingScrollPhysics(),
                        children: [
                          if (unreadCount > 0) ...[
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () =>
                                    NotificationService.instance.markAllAsRead(),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Text(
                                  'Tandai semua dibaca ($unreadCount)',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: ThemeController.instance.isDarkMode
                                        ? const Color(0xFFC7E39F)
                                        : QcumberColors.primaryGreen,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          if (fcmItems.isNotEmpty) ...[
                            _buildSectionHeader('Push Notifikasi (FCM)'),
                            ...fcmItems.map(_buildPushNotificationTile),
                            const SizedBox(height: 16),
                          ],
                          if (activityItems.isNotEmpty) ...[
                            _buildSectionHeader('Aktivitas Terbaru'),
                            ...activityItems.map(_buildPushNotificationTile),
                            const SizedBox(height: 16),
                          ],
                          if (isLoggedIn && allItems.isEmpty) ...[
                            const SizedBox(height: 60),
                            Center(
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.notifications_none_rounded,
                                    size: 54,
                                    color: isDark
                                        ? ThemeController.instance.secondaryTextColor
                                            .withValues(alpha: 0.78)
                                        : QcumberColors.sageText,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Belum ada notifikasi atau aktivitas\nuntuk ${user.displayName?.isNotEmpty == true ? user.displayName! : (user.email ?? 'akun ini')}.',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.poppins(
                                      fontSize: 13.5,
                                      color: isDark
                                          ? ThemeController.instance.secondaryTextColor
                                          : QcumberColors.sageText,
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (!isLoggedIn) ...[
                            _buildSectionHeader('Hari ini'),
                            ..._todayNotifications.map(_buildNotificationTile),
                            const SizedBox(height: 16),

                            _buildSectionHeader('Kemarin'),
                            ..._yesterdayNotifications.map(_buildNotificationTile),
                            const SizedBox(height: 16),

                            _buildSectionHeader('7 hari terakhir'),
                            ..._last7DaysNotifications.map(_buildNotificationTile),
                            const SizedBox(height: 16),

                            _buildSectionHeader('30 hari terakhir'),
                            ..._last30DaysNotifications.map(_buildNotificationTile),
                          ],
                          const SizedBox(height: 32),
                        ],
                      ),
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

  Future<void> _showFcmTokenDialog() async {
    final token =
        NotificationService.instance.fcmToken ??
        await NotificationService.instance.refreshToken();
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'FCM Token Perangkat',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w700,
            color: QcumberColors.primaryGreen,
            fontSize: 16,
          ),
        ),
        content: SelectableText(
          token ?? 'Token belum tersedia (pastikan Google Play Services aktif).',
          style: GoogleFonts.poppins(fontSize: 12),
        ),
        actions: [
          if (token != null)
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: token));
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('FCM Token disalin ke clipboard!'),
                    backgroundColor: QcumberColors.primaryGreen,
                  ),
                );
              },
              child: const Text('Salin Token'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'like':
        return Icons.favorite_rounded;
      case 'comment':
        return Icons.chat_bubble_rounded;
      case 'chat':
        return Icons.mark_chat_unread_rounded;
      case 'report':
        return Icons.report_gmailerrorred_rounded;
      case 'follow':
        return Icons.person_add_alt_1_rounded;
      default:
        return Icons.notifications_active_rounded;
    }
  }

  void _showNotificationOptions(PushNotificationEntry entry) {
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
              if (!entry.isRead)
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
                  'Hapus notifikasi',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w500,
                    color: Colors.redAccent,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  NotificationService.instance.deleteNotification(entry.id);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Notifikasi dihapus',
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

  String _labelForType(String type) {
    switch (type) {
      case 'like':
        return 'Suka';
      case 'comment':
        return 'Komentar';
      case 'chat':
        return 'Pesan';
      case 'report':
        return 'Laporan';
      case 'follow':
        return 'Mengikuti';
      default:
        return 'Notifikasi';
    }
  }

  PostItem? _matchPostForEntry(PushNotificationEntry entry) {
    final posts = PostRepository.postsNotifier.value;
    if (posts.isEmpty) return null;
    final lowerText = '${entry.title} ${entry.body}'.toLowerCase();
    for (final post in posts) {
      final uname = post.username.trim().toLowerCase();
      if (uname.isNotEmpty && lowerText.contains(uname)) {
        return post;
      }
    }
    if (entry.type == 'like' || entry.type == 'comment') {
      return posts.first;
    }
    return null;
  }

  PostItem? _matchPostForLocalItem(_NotificationItemData item) {
    final posts = PostRepository.postsNotifier.value;
    if (posts.isEmpty) return null;
    if (item.postThumbnailUrl != null) {
      for (final post in posts) {
        if (post.postImageUrl == item.postThumbnailUrl) {
          return post;
        }
      }
    }
    final uname = item.username.trim().toLowerCase();
    for (final post in posts) {
      if (post.username.trim().toLowerCase() == uname) {
        return post;
      }
    }
    return PostItem(
      id: 'notif_${item.username}_${item.timeAgo.hashCode}',
      username: item.username,
      location: 'Indonesia',
      userAvatarUrl: item.avatarUrl,
      postImageUrl: item.postThumbnailUrl ?? 'assets/feed/post_bali.png',
      timeAgo: item.timeAgo,
      caption: '${item.username} ${item.actionText}',
      isVerified: true,
    );
  }

  void _slideToPage(Widget page) {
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

  Widget _buildMediaPreview(String path, {double width = 56, double height = 56}) {
    Widget fallback() => Container(
          width: width,
          height: height,
          color: const Color(0xFFE2E8F0),
          child: const Icon(Icons.image_outlined, size: 22, color: Colors.grey),
        );
    if (path.startsWith('http')) {
      return Image.network(path, width: width, height: height, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback());
    }
    if (path.startsWith('assets/')) {
      return Image.asset(path, width: width, height: height, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback());
    }
    return Image.file(File(path), width: width, height: height, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback());
  }

  /// Slide-up tampilan kegiatan bergaya Instagram ketika item notifikasi diklik
  void _showActivitySlideSheet({
    required String type,
    required String title,
    required String body,
    required String timeLabel,
    String? avatarUrl,
    PostItem? matchedPost,
    _NotificationItemData? localItem,
    PushNotificationEntry? pushEntry,
  }) {
    final isDark = ThemeController.instance.isDarkMode;
    final sheetBg = isDark ? const Color(0xFF1E2219) : Colors.white;
    final cardBg = isDark ? const Color(0xFF282E21) : const Color(0xFFF3F8F0);
    final primaryText = ThemeController.instance.primaryTextColor;
    final secondaryText = ThemeController.instance.secondaryTextColor;
    final accentGreen =
        isDark ? QcumberColors.limeGreen : QcumberColors.primaryGreen;

    final String chatContactName = type == 'chat'
        ? (title.replaceFirst('Pesan ke ', '').trim().isNotEmpty
            ? title.replaceFirst('Pesan ke ', '').trim()
            : 'shawn')
        : '';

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
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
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

                    // Header tipe kegiatan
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
                                _iconForType(type),
                                size: 15,
                                color: accentGreen,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _labelForType(type),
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
                        if (avatarUrl != null && avatarUrl.isNotEmpty)
                          ClipOval(
                            child: _buildMediaPreview(
                              avatarUrl,
                              width: 48,
                              height: 48,
                            ),
                          )
                        else
                          Container(
                            width: 48,
                            height: 48,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: QcumberColors.primaryGreen,
                            ),
                            child: Icon(
                              _iconForType(type),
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
                                title,
                                style: GoogleFonts.poppins(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: primaryText,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                body,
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

                    // Kartu pratinjau kegiatan (seperti Instagram)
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
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: _buildMediaPreview(
                                matchedPost.postImageUrl,
                                width: 68,
                                height: 68,
                              ),
                            ),
                            const SizedBox(width: 12),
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
                            _slideToPage(PostDetailPage(post: matchedPost));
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
                    ] else if (type == 'chat') ...[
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
                              Icons.chat_bubble_outline_rounded,
                              color: accentGreen,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '"$body"',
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
                          onPressed: () {
                            Navigator.pop(ctx);
                            _slideToPage(
                              ChatRoomScreen(contactName: chatContactName),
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
                    ] else if (type == 'follow' && localItem != null) ...[
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pop(ctx);
                                _slideToPage(
                                  UserProfilePage(
                                    creatorData: {
                                      'username': localItem.username,
                                      'handle':
                                          '@${localItem.username.toLowerCase().replaceAll(' ', '')}',
                                      'avatarUrl': localItem.avatarUrl,
                                      'isFollowing': localItem.isFollowing,
                                      'isVerified': true,
                                    },
                                  ),
                                );
                              },
                              icon: const Icon(Icons.person_outline_rounded, size: 18),
                              label: Text(
                                'Lihat Profil',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: accentGreen,
                                side: BorderSide(color: accentGreen),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                minimumSize: const Size.fromHeight(44),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                setState(() {
                                  localItem.isFollowing =
                                      !localItem.isFollowing;
                                });
                                setSheetState(() {});
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: localItem.isFollowing
                                    ? const Color(0xFFDEEBCE)
                                    : QcumberColors.primaryGreen,
                                foregroundColor: localItem.isFollowing
                                    ? QcumberColors.primaryGreen
                                    : Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                minimumSize: const Size.fromHeight(44),
                              ),
                              child: Text(
                                localItem.isFollowing
                                    ? 'Mengikuti'
                                    : 'Ikuti Balik',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          ),
                        ],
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
                                'Aktivitas tercatat dan sudah dibaca.',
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

                    if (pushEntry != null) ...[
                      const SizedBox(height: 10),
                      Center(
                        child: TextButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            NotificationService.instance
                                .deleteNotification(pushEntry.id);
                          },
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: Colors.redAccent,
                          ),
                          label: Text(
                            'Hapus Notifikasi',
                            style: GoogleFonts.poppins(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: Colors.redAccent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPushNotificationTile(PushNotificationEntry entry) {
    final isDark = ThemeController.instance.isDarkMode;
    final hh = entry.receivedAt.hour.toString().padLeft(2, '0');
    final mm = entry.receivedAt.minute.toString().padLeft(2, '0');
    final unreadBg = isDark
        ? const Color(0xFF34422C)
        : const Color(0xFFE9F4E4);
    final matchedPost = _matchPostForEntry(entry);

    return Material(
      color: entry.isRead ? Colors.transparent : unreadBg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          NotificationService.instance.markAsRead(entry.id);
          _showActivitySlideSheet(
            type: entry.type,
            title: entry.title,
            body: entry.body,
            timeLabel: 'Pukul $hh:$mm',
            matchedPost: matchedPost,
            pushEntry: entry,
          );
        },
        onLongPress: () => _showNotificationOptions(entry),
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
                  color: entry.isRead
                      ? QcumberColors.cucumberGreen
                      : QcumberColors.primaryGreen,
                ),
                child: Icon(
                  _iconForType(entry.type),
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
                            entry.isRead ? FontWeight.w500 : FontWeight.w700,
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
              if (!entry.isRead)
                Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.only(left: 8, right: 6),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFF419213),
                  ),
                ),
              if (matchedPost != null)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: _buildMediaPreview(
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

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4.0, bottom: 12.0, top: 4.0),
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: ThemeController.instance.primaryTextColor,
        ),
      ),
    );
  }

  Widget _buildNotificationTile(_NotificationItemData item) {
    final theme = ThemeController.instance;
    final matchedPost =
        item.isFollowAction ? null : _matchPostForLocalItem(item);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          _showActivitySlideSheet(
            type: item.isFollowAction
                ? 'follow'
                : (item.actionText.toLowerCase().contains('komentar')
                    ? 'comment'
                    : 'like'),
            title: item.username,
            body: item.actionText,
            timeLabel: item.timeAgo,
            avatarUrl: item.avatarUrl,
            matchedPost: matchedPost,
            localItem: item,
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Foto Avatar Bulat
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: QcumberColors.cucumberGreen.withValues(alpha: 0.5),
                    width: 1.2,
                  ),
                ),
                child: ClipOval(
                  child: Image.asset(
                    item.avatarUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Icon(
                      Icons.person,
                      color: theme.primaryTextColor,
                      size: 26,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Teks Pesan Notifikasi & Timestamp
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RichText(
                      text: TextSpan(
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: theme.secondaryTextColor,
                          height: 1.3,
                        ),
                        children: [
                          TextSpan(
                            text: item.username,
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: theme.primaryTextColor,
                            ),
                          ),
                          TextSpan(text: ' ${item.actionText}'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.timeAgo,
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w400,
                        color: theme.secondaryTextColor.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),

              // Bagian Kanan: Thumbnail Post atau Tombol "Ikuti"
              if (item.postThumbnailUrl != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(
                    item.postThumbnailUrl!,
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      width: 44,
                      height: 44,
                      color: const Color(0xFFE2E8F0),
                      child: const Icon(Icons.image, size: 20, color: Colors.grey),
                    ),
                  ),
                )
              else if (item.isFollowAction)
                SizedBox(
                  height: 32,
                  child: ElevatedButton(
                    onPressed: () {
                      setState(() {
                        item.isFollowing = !item.isFollowing;
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: item.isFollowing
                          ? const Color(0xFFDEEBCE)
                          : QcumberColors.primaryGreen,
                      foregroundColor: item.isFollowing
                          ? QcumberColors.primaryGreen
                          : Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      item.isFollowing ? 'Mengikuti' : 'Ikuti',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

