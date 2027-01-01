import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';

import '../firebase/auth_service.dart';
import '../firebase/notification_service.dart';
import '../firebase/social_service.dart';
import '../mode_gelap_terang/theme_controller.dart';
import '../models/post_item.dart';
import '../pembuatan_feed/post_detail_page.dart';
import '../profil/user_profil_page.dart';
import '../screens/chat_room_screen.dart';
import '../services/api_service.dart';
import '../theme/qcumber_colors.dart';

/// Halaman Riwayat Notifikasi & Aktivitas Qcumber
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

    final hh = entry.receivedAt.hour.toString().padLeft(2, '0');
    final mm = entry.receivedAt.minute.toString().padLeft(2, '0');
    PostItem? matchedPost = _matchPostForEntry(entry);
    final targetId = entry.targetId;
    if (matchedPost == null &&
        targetId != null &&
        targetId.isNotEmpty &&
        (entry.type == 'like' ||
            entry.type == 'comment' ||
            entry.type == 'post')) {
      matchedPost = await NotificationService.instance.findOrFetchPost(targetId);
      if (!mounted) return;
    }

    _showActivitySlideSheet(
      entry: entry,
      isActivity: isActivity,
      timeLabel: 'Pukul $hh:$mm',
      matchedPost: matchedPost,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeController.instance.isDarkMode;
    final primaryText = ThemeController.instance.primaryTextColor;
    final secondaryText = ThemeController.instance.secondaryTextColor;
    final accentColor =
        isDark ? const Color(0xFFC7E39F) : QcumberColors.primaryGreen;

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

                    // 3. Isi 2 Tab dengan animasi slide masuk halus
                    Expanded(
                      child: AnimatedBuilder(
                        animation: _entranceController,
                        builder: (context, tabChild) {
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
                              child: tabChild,
                            ),
                          );
                        },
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

  String _labelForType(String type) {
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

  PostItem? _matchPostForEntry(PushNotificationEntry entry) {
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

  Widget _buildMediaPreview(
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

  /// Slide-up tampilan kegiatan bergaya Instagram ketika item notifikasi/aktivitas diklik
  void _showActivitySlideSheet({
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
                            _iconForType(entry.type),
                            size: 15,
                            color: accentGreen,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _labelForType(entry.type),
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
                        _iconForType(entry.type),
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

                // Kartu pratinjau kegiatan (bergaya Instagram)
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
                            child: _buildMediaPreview(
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
                          _iconForType(entry.type),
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
                        if (!mounted) return;
                        _slideToPage(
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
                        if (!mounted || profile == null) return;
                        _slideToPage(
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
                                ? 'Aktivitas Anda telah tercatat di Qcumber.'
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
    final unreadBg =
        isDark ? const Color(0xFF34422C) : const Color(0xFFE9F4E4);
    final matchedPost = _matchPostForEntry(entry);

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
}
