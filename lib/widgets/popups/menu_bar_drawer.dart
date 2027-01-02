import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../firebase/auth_service.dart';
import '../../firebase/notification_service.dart';
import '../../fitur pendukung/aktivitas_page.dart';
import '../../fitur pendukung/disimpan_page.dart';
import '../../fitur pendukung/notifikasi_page.dart';
import '../../fitur pendukung/pengaturan_page.dart';
import '../../mode_gelap_terang/theme_controller.dart';
import '../../screens/login_screen.dart';
import '../../theme/qcumber_colors.dart';
import 'logout_dialog.dart';

/// Menu Bar Drawer Qcumber (Desain Figma Menu Bar.png, lebar 220px).
class MenuBarDrawer extends StatelessWidget {
  final VoidCallback? onProfileTap;
  final VoidCallback? onNotificationTap;
  final VoidCallback? onSavedTap;
  final VoidCallback? onActivityTap;
  final VoidCallback? onSettingsTap;
  final VoidCallback? onLogoutTap;

  const MenuBarDrawer({
    super.key,
    this.onProfileTap,
    this.onNotificationTap,
    this.onSavedTap,
    this.onActivityTap,
    this.onSettingsTap,
    this.onLogoutTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeController.instance.isDarkMode;
    final user = AuthService.instance.currentUser;
    final displayName =
        (user?.displayName != null && user!.displayName!.isNotEmpty)
            ? user.displayName!
            : 'Pengguna Qcumber';
    final photoUrl = user?.photoURL ?? '';

    return Drawer(
      width: 224,
      elevation: 6,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.horizontal(right: Radius.circular(24)),
          gradient: isDark
              ? QcumberColors.darkModeGradient
              : const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFFDBE6D5),
                    Color(0xFFFBFCFA),
                    Color(0xFFFBFCFA),
                  ],
                  stops: [0.0, 0.30, 1.0],
                ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),

              // 1. Profil Pengguna Header: Avatar + Nama Akun Asli
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    Navigator.pop(context);
                    onProfileTap?.call();
                  },
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: QcumberColors.cucumberGreen,
                            width: 1.5,
                          ),
                        ),
                        child: ClipOval(
                          child: photoUrl.startsWith('http')
                              ? Image.network(
                                  photoUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const Icon(
                                    Icons.account_circle,
                                    size: 40,
                                    color: QcumberColors.primaryGreen,
                                  ),
                                )
                              : const Icon(
                                  Icons.account_circle,
                                  size: 40,
                                  color: QcumberColors.primaryGreen,
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          displayName,
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: ThemeController.instance.primaryTextColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 40),

              ListenableBuilder(
                listenable: NotificationService.instance,
                builder: (context, _) {
                  final unread = NotificationService.instance.unreadCount;
                  return _buildDrawerItem(
                    iconAsset: 'assets/feed/icon_drawer_notifikasi.png',
                    fallbackIcon: Icons.notifications_none_rounded,
                    title: 'Notifikasi',
                    badgeCount: unread,
                    onTap: () {
                      final navigator = Navigator.of(context);
                      navigator.pop();
                      if (onNotificationTap != null) {
                        onNotificationTap!();
                      } else {
                        navigator.push(
                          PageRouteBuilder(
                            pageBuilder:
                                (context, animation, secondaryAnimation) =>
                                    const NotifikasiPage(),
                            transitionsBuilder: (context, animation,
                                secondaryAnimation, child) {
                              final slide = Tween<Offset>(
                                begin: const Offset(1.0, 0.0),
                                end: Offset.zero,
                              ).animate(
                                CurvedAnimation(
                                  parent: animation,
                                  curve: Curves.easeOutCubic,
                                ),
                              );
                              final fade = CurvedAnimation(
                                parent: animation,
                                curve: Curves.easeOut,
                              );
                              return FadeTransition(
                                opacity: fade,
                                child: SlideTransition(
                                  position: slide,
                                  child: child,
                                ),
                              );
                            },
                            transitionDuration:
                                const Duration(milliseconds: 380),
                          ),
                        );
                      }
                    },
                  );
                },
              ),

              const SizedBox(height: 24),

              _buildDrawerItem(
                iconAsset: 'assets/feed/icon_drawer_disimpan.png',
                fallbackIcon: Icons.bookmark_border_rounded,
                title: 'Disimpan',
                onTap: () {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  if (onSavedTap != null) {
                    onSavedTap!();
                  } else {
                    navigator.push(
                      MaterialPageRoute(
                        builder: (context) => const DisimpanPage(),
                      ),
                    );
                  }
                },
              ),

              const SizedBox(height: 24),

              _buildDrawerItem(
                iconAsset: 'assets/feed/icon_drawer_aktivitas.png',
                fallbackIcon: Icons.history_rounded,
                title: 'Aktivitas Anda',
                onTap: () {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  if (onActivityTap != null) {
                    onActivityTap!();
                  } else {
                    navigator.push(
                      MaterialPageRoute(
                        builder: (context) => const AktivitasPage(),
                      ),
                    );
                  }
                },
              ),

              const SizedBox(height: 24),

              _buildDrawerItem(
                iconAsset: 'assets/feed/icon_drawer_pengaturan.png',
                fallbackIcon: Icons.settings_outlined,
                title: 'Pengaturan',
                onTap: () {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  if (onSettingsTap != null) {
                    onSettingsTap!();
                  } else {
                    navigator.push(
                      MaterialPageRoute(
                        builder: (context) => const PengaturanPage(),
                      ),
                    );
                  }
                },
              ),

              const Spacer(),

              _buildDrawerItem(
                iconAsset: 'assets/feed/icon_drawer_keluar.png',
                fallbackIcon: Icons.logout_rounded,
                title: 'Keluar',
                onTap: () {
                  Navigator.pop(context);
                  if (onLogoutTap != null) {
                    onLogoutTap!();
                  } else {
                    showLogoutConfirmationDialog(
                      context,
                      onConfirmLogout: () async {
                        final navigator = Navigator.of(context);
                        await AuthService.instance.signOut();
                        navigator.pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (context) => const LoginScreen(),
                          ),
                          (route) => false,
                        );
                      },
                    );
                  }
                },
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDrawerItem({
    required String iconAsset,
    required IconData fallbackIcon,
    required String title,
    required VoidCallback onTap,
    int badgeCount = 0,
  }) {
    final color = ThemeController.instance.primaryTextColor;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 6.0),
        child: Row(
          children: [
            Image.asset(
              iconAsset,
              width: 24,
              height: 24,
              color: color,
              errorBuilder: (context, error, stackTrace) => Icon(
                fallbackIcon,
                color: color,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (badgeCount > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF165540),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  badgeCount > 99 ? '99+' : '$badgeCount',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
