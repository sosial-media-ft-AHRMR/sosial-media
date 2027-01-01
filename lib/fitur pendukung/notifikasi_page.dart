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
import '../services/api_service.dart';
import '../theme/qcumber_colors.dart';

/// Halaman Riwayat Notifikasi Qcumber
class NotifikasiPage extends StatefulWidget {
  const NotifikasiPage({super.key});

  @override
  State<NotifikasiPage> createState() => _NotifikasiPageState();
}

class _NotifikasiPageState extends State<NotifikasiPage> {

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
      final post = matches.isNotEmpty
          ? matches.first
          : await NotificationService.instance.findOrFetchPost(targetId);
      if (!mounted) return;
      if (post != null) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PostDetailPage(post: post),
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
                    // 1. Header: Back + Judul (tekan lama untuk diagnostik developer) + Tes Pop-up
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
                          GestureDetector(
                            onLongPress: _showFcmTokenDialog,
                            child: Text(
                              'Notifikasi',
                              style: GoogleFonts.poppins(
                                fontSize: 25,
                                fontWeight: FontWeight.w700,
                                color: primaryText,
                              ),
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
                              ] else ...[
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
                                        isLoggedIn
                                            ? 'Belum ada notifikasi dari teman.\nLike, komentar, follow, pesan & panggilan\nakan muncul di sini.'
                                            : 'Silakan masuk untuk melihat notifikasi dari teman.',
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
    bool? backendFcmReady = await ApiService.checkBackendFcmReady();
    final permissionOk = NotificationService.instance.permissionGranted;
    if (!mounted) return;

    final urlController = TextEditingController(text: ApiService.baseUrl);
    bool isChecking = false;
    String? checkNote;

    String describeBackend(bool? ready) {
      if (ready == true) {
        return 'Siap (Service Account JSON terpasang)';
      }
      if (ready == false) {
        return 'Belum siap (firebase-service-account.json belum ada di qcumber-api/config/)';
      }
      final err = ApiService.lastConnectionError;
      if (err != null && err.isNotEmpty) {
        return 'Tidak terjangkau ($err)';
      }
      return 'Tidak terjangkau (pastikan Wi-Fi sama / adb reverse & URL benar)';
    }

    Future<void> runCheck(StateSetter setDialogState) async {
      setDialogState(() {
        isChecking = true;
        checkNote = 'Menghubungi server...';
      });
      ApiService.setCustomBaseUrl(urlController.text);
      final ready = await ApiService.checkBackendFcmReady();
      if (!mounted) return;
      urlController.text = ApiService.baseUrl;
      final now = DateTime.now();
      final hh = now.hour.toString().padLeft(2, '0');
      final mm = now.minute.toString().padLeft(2, '0');
      final ss = now.second.toString().padLeft(2, '0');
      setDialogState(() {
        backendFcmReady = ready;
        isChecking = false;
        checkNote = ready == true
            ? 'Terhubung & FCM siap! ($hh:$mm:$ss)'
            : (ready == false
                ? 'Terhubung ke API, tapi SA JSON belum ada ($hh:$mm:$ss)'
                : 'Gagal terhubung ($hh:$mm:$ss)');
      });
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            'Status & FCM Token Perangkat',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w700,
              color: QcumberColors.primaryGreen,
              fontSize: 16,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Izin Notifikasi HP: ${permissionOk ? "Aktif" : "Belum aktif"}',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pengirim FCM Server: ${describeBackend(backendFcmReady)}',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: backendFcmReady == true
                        ? QcumberColors.primaryGreen
                        : null,
                    fontWeight:
                        backendFcmReady == true ? FontWeight.w600 : null,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'URL Server qcumber-api:',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                TextField(
                  controller: urlController,
                  style: GoogleFonts.poppins(fontSize: 11.5),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    hintText: 'http://127.0.0.1:8080/qcumber-api',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    TextButton(
                      onPressed: isChecking
                          ? null
                          : () {
                              urlController.text =
                                  'http://127.0.0.1:8080/qcumber-api';
                              runCheck(setDialogState);
                            },
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Pakai USB 8080',
                        style: GoogleFonts.poppins(fontSize: 11),
                      ),
                    ),
                    TextButton.icon(
                      onPressed:
                          isChecking ? null : () => runCheck(setDialogState),
                      icon: isChecking
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.sync_rounded, size: 16),
                      label: Text(
                        isChecking ? 'Mengecek...' : 'Cek Koneksi',
                        style: GoogleFonts.poppins(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
                if (checkNote != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    checkNote!,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: backendFcmReady == true
                          ? QcumberColors.primaryGreen
                          : Colors.redAccent,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  'FCM Token:',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  token ??
                      'Token belum tersedia (pastikan Google Play Services aktif).',
                  style: GoogleFonts.poppins(fontSize: 11.5),
                ),
              ],
            ),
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
      ),
    );
    urlController.dispose();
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
}

