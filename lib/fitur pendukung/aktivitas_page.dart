import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../firebase/auth_service.dart';
import '../firebase/notification_service.dart';
import '../mode_gelap_terang/theme_controller.dart';
import 'notification_entry_ui.dart';

/// Halaman Riwayat Aktivitas Anda (log aksi sosial pengguna sendiri tanpa status unread).
class AktivitasPage extends StatefulWidget {
  const AktivitasPage({super.key});

  @override
  State<AktivitasPage> createState() => _AktivitasPageState();
}

class _AktivitasPageState extends State<AktivitasPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;
  Timer? _entranceTimer;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _entranceTimer = Timer(const Duration(milliseconds: 50), () {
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

    return Scaffold(
      body: Container(
        decoration: buildNotificationBackgroundDecoration(isDark),
        child: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: NotificationService.instance,
            builder: (context, _) {
              final isLoggedIn = AuthService.instance.currentUser != null;
              // Sembunyikan log chat/panggilan lama karena sudah punya halaman chat sendiri.
              final activityItems = NotificationService.instance.activities
                  .where((e) => e.type != 'chat' && e.type != 'call')
                  .toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                        Text(
                          'Aktivitas Anda',
                          style: GoogleFonts.poppins(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: primaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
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
                            offset: Offset(24.0 * (1.0 - slideValue), 0),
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
                          if (activityItems.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.only(
                                left: 4.0,
                                bottom: 12.0,
                                top: 2.0,
                              ),
                              child: Text(
                                'Riwayat Aktivitas',
                                style: GoogleFonts.poppins(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: primaryText,
                                ),
                              ),
                            ),
                            ...activityItems.map(
                              (e) => NotificationEntryTile(
                                entry: e,
                                isActivity: true,
                              ),
                            ),
                            const SizedBox(height: 16),
                          ] else ...[
                            const SizedBox(height: 80),
                            Center(
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.history_rounded,
                                    size: 54,
                                    color:
                                        secondaryText.withValues(alpha: 0.78),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    isLoggedIn
                                        ? 'Belum ada aktivitas.\nPostingan, suka, komentar, dan akun yang Anda ikuti\ntercatat di sini.'
                                        : 'Silakan masuk untuk melihat riwayat aktivitas Anda.',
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
}
