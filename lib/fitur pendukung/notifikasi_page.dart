import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';

import '../firebase/auth_service.dart';
import '../firebase/notification_service.dart';
import '../firebase/social_service.dart';
import '../models/post_item.dart';
import '../mode_gelap_terang/theme_controller.dart';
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

class _NotifikasiPageState extends State<NotifikasiPage> {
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

  Future<void> _handleNotificationTap(
    PushNotificationEntry entry, {
    required bool isActivity,
  }) async {
    if (isActivity) {
      await NotificationService.instance.markActivityAsRead(entry.id);
    } else {
      await NotificationService.instance.markAsRead(entry.id);
    }
    if (!mounted) return;

    final targetId = entry.targetId;
    if (targetId == null || targetId.isEmpty) return;

    if (entry.type == 'like' || entry.type == 'comment' || entry.type == 'post') {
      final matches = PostRepository.postsNotifier.value
          .where((p) => p.id == targetId)
          .toList();
      if (matches.isNotEmpty) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PostDetailPage(post: matches.first),
          ),
        );
      }
      return;
    }

    if (entry.type == 'chat' || entry.type == 'call') {
      final peerUid = isActivity ? targetId : (entry.actorUid ?? targetId);
      if (peerUid.isEmpty) return;
      final profile = await SocialService.instance.fetchUserProfile(peerUid);
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(
            contactName: profile?.name ?? 'Teman',
            avatarAsset: profile?.photoUrl ?? '',
            peerUid: peerUid,
            peerUsername: profile?.username ?? '',
          ),
        ),
      );
      return;
    }

    if (entry.type == 'follow') {
      final peerUid = isActivity ? targetId : (entry.actorUid ?? targetId);
      if (peerUid.isEmpty) return;
      final profile = await SocialService.instance.fetchUserProfile(peerUid);
      if (!mounted || profile == null) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => UserProfilePage(
            creatorData: profile.toCreatorMap(),
            showBackButton: true,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeController.instance.isDarkMode;
    final primaryText = ThemeController.instance.primaryTextColor;
    final secondaryText = ThemeController.instance.secondaryTextColor;
    final accentColor = isDark
        ? const Color(0xFFC7E39F)
        : QcumberColors.primaryGreen;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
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
            child: ListenableBuilder(
              listenable: NotificationService.instance,
              builder: (context, _) {
                final user = AuthService.instance.currentUser;
                final isLoggedIn = user != null;
                final notifItems =
                    NotificationService.instance.incomingNotifications;
                final activityItems = NotificationService.instance.activities;
                final unreadNotif =
                    NotificationService.instance.unreadNotificationCount;
                final unreadAct =
                    NotificationService.instance.unreadActivityCount;
                final permissionOk =
                    NotificationService.instance.permissionGranted;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Header: Back + Judul + Tes Notif + Token
                    Padding(
                      padding: const EdgeInsets.only(
                          left: 16.0, right: 16.0, top: 12.0, bottom: 8.0),
                      child: Row(
                        children: [
                          IconButton(
                            icon: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: primaryText,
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
                              fontSize: 25,
                              fontWeight: FontWeight.w700,
                              color: primaryText,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              if (!permissionOk) {
                                await NotificationService.instance
                                    .requestNotificationPermission();
                              }
                              await NotificationService.instance
                                  .sendTestPopupNotification();
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Tes notifikasi pop-up dikirim!',
                                    style: GoogleFonts.poppins(fontSize: 12.5),
                                  ),
                                  backgroundColor: QcumberColors.primaryGreen,
                                  duration: const Duration(seconds: 1),
                                ),
                              );
                            },
                            icon: Icon(Icons.notifications_active_rounded,
                                size: 16, color: accentColor),
                            label: Text(
                              'Tes Pop-up',
                              style: GoogleFonts.poppins(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: accentColor,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              minimumSize: Size.zero,
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.key_rounded,
                              color: primaryText,
                              size: 20,
                            ),
                            tooltip: 'Lihat FCM Token',
                            onPressed: _showFcmTokenDialog,
                          ),
                        ],
                      ),
                    ),

                    if (!permissionOk)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                        child: InkWell(
                          onTap: () async {
                            final granted = await NotificationService.instance
                                .requestNotificationPermission();
                            if (!granted) {
                              await Geolocator.openAppSettings();
                            }
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF473A20)
                                  : const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'Izin notifikasi HP belum aktif. Ketuk di sini untuk mengaktifkan / buka pengaturan aplikasi.',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: isDark
                                    ? const Color(0xFFFFDFB0)
                                    : const Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ),
                      ),

                    // 2. Tab Bar: Notifikasi (dari orang lain) vs Aktivitas (aksi sendiri)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18.0),
                      child: TabBar(
                        labelColor: accentColor,
                        unselectedLabelColor: secondaryText,
                        indicatorColor: accentColor,
                        indicatorWeight: 2.5,
                        labelStyle: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                        unselectedLabelStyle: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                        tabs: [
                          Tab(
                            text: unreadNotif > 0
                                ? 'Notifikasi ($unreadNotif)'
                                : 'Notifikasi',
                          ),
                          Tab(
                            text: unreadAct > 0
                                ? 'Aktivitas ($unreadAct)'
                                : 'Aktivitas',
                          ),
                        ],
                      ),
                    ),

                    // 3. Isi 2 Tab
                    Expanded(
                      child: TabBarView(
                        children: [
                          // TAB 1: NOTIFIKASI (dari orang lain)
                          ListView(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18.0, vertical: 10.0),
                            physics: const BouncingScrollPhysics(),
                            children: [
                              if (unreadNotif > 0)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: () => NotificationService
                                        .instance
                                        .markAllAsRead(),
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: Text(
                                      'Tandai semua dibaca ($unreadNotif)',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: accentColor,
                                      ),
                                    ),
                                  ),
                                ),
                              if (notifItems.isNotEmpty) ...[
                                _buildSectionHeader('Notifikasi Masuk'),
                                ...notifItems.map((e) =>
                                    _buildPushNotificationTile(e,
                                        isActivity: false)),
                                const SizedBox(height: 16),
                              ],
                              if (isLoggedIn && notifItems.isEmpty) ...[
                                const SizedBox(height: 60),
                                Center(
                                  child: Column(
                                    children: [
                                      Icon(
                                        Icons.notifications_none_rounded,
                                        size: 54,
                                        color: secondaryText
                                            .withValues(alpha: 0.78),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        'Belum ada notifikasi dari teman.\nLike, komentar, follow, pesan & panggilan\nakan muncul di sini.',
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.poppins(
                                          fontSize: 13.5,
                                          color: secondaryText,
                                          height: 1.45,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              if (!isLoggedIn) ...[
                                _buildSectionHeader('Hari ini'),
                                ..._todayNotifications
                                    .map(_buildNotificationTile),
                                const SizedBox(height: 16),
                                _buildSectionHeader('Kemarin'),
                                ..._yesterdayNotifications
                                    .map(_buildNotificationTile),
                                const SizedBox(height: 16),
                                _buildSectionHeader('7 hari terakhir'),
                                ..._last7DaysNotifications
                                    .map(_buildNotificationTile),
                                const SizedBox(height: 16),
                                _buildSectionHeader('30 hari terakhir'),
                                ..._last30DaysNotifications
                                    .map(_buildNotificationTile),
                              ],
                              const SizedBox(height: 32),
                            ],
                          ),

                          // TAB 2: AKTIVITAS (aksi kita sendiri)
                          ListView(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18.0, vertical: 10.0),
                            physics: const BouncingScrollPhysics(),
                            children: [
                              if (unreadAct > 0)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: () => NotificationService
                                        .instance
                                        .markAllActivitiesAsRead(),
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: Text(
                                      'Tandai semua dibaca ($unreadAct)',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: accentColor,
                                      ),
                                    ),
                                  ),
                                ),
                              if (activityItems.isNotEmpty) ...[
                                _buildSectionHeader('Aktivitas Anda'),
                                ...activityItems.map((e) =>
                                    _buildPushNotificationTile(e,
                                        isActivity: true)),
                                const SizedBox(height: 16),
                              ] else ...[
                                const SizedBox(height: 60),
                                Center(
                                  child: Column(
                                    children: [
                                      Icon(
                                        Icons.history_rounded,
                                        size: 54,
                                        color: secondaryText
                                            .withValues(alpha: 0.78),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        'Belum ada aktivitas.\nLike, komentar, follow, pesan & postingan\nyang Anda buat tercatat di sini.',
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.poppins(
                                          fontSize: 13.5,
                                          color: secondaryText,
                                          height: 1.45,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 32),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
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

  void _showNotificationOptions(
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
                    if (isActivity) {
                      NotificationService.instance.markActivityAsRead(entry.id);
                    } else {
                      NotificationService.instance.markAsRead(entry.id);
                    }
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

  Widget _buildPushNotificationTile(
    PushNotificationEntry entry, {
    required bool isActivity,
  }) {
    final isDark = ThemeController.instance.isDarkMode;
    final hh = entry.receivedAt.hour.toString().padLeft(2, '0');
    final mm = entry.receivedAt.minute.toString().padLeft(2, '0');
    final unreadBg = isDark
        ? const Color(0xFF34422C)
        : const Color(0xFFE9F4E4);

    return Material(
      color: entry.isRead ? Colors.transparent : unreadBg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _handleNotificationTap(entry, isActivity: isActivity),
        onLongPress: () =>
            _showNotificationOptions(entry, isActivity: isActivity),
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
                  margin: const EdgeInsets.only(left: 8),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFF419213),
                  ),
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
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
    );
  }
}

