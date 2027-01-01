import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';

import '../firebase/auth_service.dart';
import '../firebase/notification_service.dart';
import '../mode_gelap_terang/theme_controller.dart';
import '../services/api_service.dart';
import '../theme/qcumber_colors.dart';
import 'notification_entry_ui.dart';

/// Halaman Notifikasi Qcumber (khusus interaksi masuk dari pengguna lain).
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

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeController.instance.isDarkMode;
    final primaryText = ThemeController.instance.primaryTextColor;
    final secondaryText = ThemeController.instance.secondaryTextColor;
    final accentColor =
        isDark ? const Color(0xFFC7E39F) : QcumberColors.primaryGreen;

    return Scaffold(
      body: Container(
        decoration: buildNotificationBackgroundDecoration(isDark),
        child: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: NotificationService.instance,
            builder: (context, _) {
              final isLoggedIn = AuthService.instance.currentUser != null;
              final notifItems =
                  NotificationService.instance.incomingNotifications;
              final unreadNotif =
                  NotificationService.instance.unreadNotificationCount;
              final permissionOk =
                  NotificationService.instance.permissionGranted;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Header: Back + Judul (tekan lama untuk diagnostik developer) + Tes Pop-up
                  Padding(
                    padding: const EdgeInsets.only(
                      left: 16.0,
                      right: 16.0,
                      top: 12.0,
                      bottom: 8.0,
                    ),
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
                          icon: Icon(
                            Icons.notifications_active_rounded,
                            size: 16,
                            color: accentColor,
                          ),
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
                              horizontal: 8,
                              vertical: 4,
                            ),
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
                            horizontal: 12,
                            vertical: 8,
                          ),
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

                  // 2. Daftar Notifikasi Masuk (dari orang lain)
                  Expanded(
                    child: AnimatedBuilder(
                      animation: _entranceController,
                      builder: (context, child) {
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
                            child: child,
                          ),
                        );
                      },
                      child: ListView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18.0,
                          vertical: 10.0,
                        ),
                        physics: const BouncingScrollPhysics(),
                        children: [
                          if (unreadNotif > 0)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () => NotificationService.instance
                                    .markAllAsRead(),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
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
                            ...notifItems.map(
                              (e) => NotificationEntryTile(
                                entry: e,
                                isActivity: false,
                              ),
                            ),
                            const SizedBox(height: 16),
                          ] else ...[
                            const SizedBox(height: 80),
                            Center(
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.notifications_none_rounded,
                                    size: 54,
                                    color:
                                        secondaryText.withValues(alpha: 0.78),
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
                    ),
                  ),
                ],
              );
            },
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
