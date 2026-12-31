import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../firebase/auth_service.dart';
import '../informasi_pribadi/informasi_pribadi_page.dart';
import '../laporkan_masalah/laporkan_masalah_page.dart';
import '../mode_gelap_terang/theme_controller.dart';
import '../pengaturan/pengaturan.dart';
import '../pusat bantuan/pusat_bantuan_page.dart';
import '../screens/login_screen.dart';
import '../theme/qcumber_colors.dart';
import '../widgets/popups/logout_dialog.dart';
import '../widgets/popups/switch_account_sheet.dart';

/// Halaman Pengaturan Qcumber
/// Konversi presisi dari Desain Figma "Pengaturan.png" dan mendukung Mode Gelap/Terang penuh
class PengaturanPage extends StatefulWidget {
  const PengaturanPage({super.key});

  @override
  State<PengaturanPage> createState() => _PengaturanPageState();
}

class _PengaturanPageState extends State<PengaturanPage> {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeController.instance,
      builder: (context, _) {
        final theme = ThemeController.instance;
        final isDark = theme.isDarkMode;
        final user = AuthService.instance.currentUser;
        final displayName =
            (user?.displayName != null && user!.displayName!.isNotEmpty)
                ? user.displayName!
                : 'Alexumber';
        final avatarUrl =
            (user?.photoURL != null && user!.photoURL!.isNotEmpty)
                ? user.photoURL!
                : 'assets/feed/alexumber_avatar.jpg';

        final Color headerColor = theme.primaryTextColor;
        final Color sectionHeaderColor =
            isDark ? const Color(0xFFC7E39F) : QcumberColors.primaryGreen;
        final Color itemColor = theme.primaryTextColor;
        final Color chevronColor =
            isDark ? const Color(0xFFAED09B) : QcumberColors.primaryGreen;

        return Scaffold(
          backgroundColor: isDark ? const Color(0xFF10140E) : Colors.white,
          body: Container(
            decoration: BoxDecoration(
              gradient: theme.settingsGradient,
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Bilah Atas: Tombol Kembali (<) + Judul "Pengaturan"
                  Padding(
                    padding: const EdgeInsets.only(
                      left: 16.0,
                      right: 20.0,
                      top: 12.0,
                      bottom: 12.0,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: headerColor,
                            size: 22,
                          ),
                          onPressed: () => Navigator.pop(context),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                        const SizedBox(width: 14),
                        Text(
                          'Pengaturan',
                          style: GoogleFonts.poppins(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: headerColor,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 2. Konten Pengaturan Scrollable
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.zero,
                      physics: const BouncingScrollPhysics(),
                      children: [
                        // ==========================================
                        // SEKSI 1: AKUN
                        // ==========================================
                        _buildSectionHeader('Akun', sectionHeaderColor),
                        _buildSettingsItem(
                          icon: Icons.person_outline_rounded,
                          title: 'Informasi Pribadi',
                          titleColor: itemColor,
                          iconColor: itemColor,
                          chevronColor: chevronColor,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const InformasiPribadiPage(),
                              ),
                            );
                          },
                        ),
                        _buildThinDivider(theme.dividerColor),
                        _buildSettingsItem(
                          icon: Icons.lock_outline_rounded,
                          title: 'Privasi dan Keamanan',
                          titleColor: itemColor,
                          iconColor: itemColor,
                          chevronColor: chevronColor,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const PrivasiKeamananPage(),
                              ),
                            );
                          },
                        ),
                        _buildThinDivider(theme.dividerColor),
                        _buildSettingsItem(
                          icon: Icons.swap_vert_rounded,
                          title: 'Pengunaan Data',
                          titleColor: itemColor,
                          iconColor: itemColor,
                          chevronColor: chevronColor,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const PenggunaanDataPage(),
                              ),
                            );
                          },
                        ),

                        // Pembatas Tebal Antar Bagian
                        _buildThickSectionDivider(theme.sectionDividerColor),

                        // ==========================================
                        // SEKSI 2: PRIVASI
                        // ==========================================
                        _buildSectionHeader('Privasi', sectionHeaderColor),
                        _buildSettingsItem(
                          customIcon: _buildPrivateAccountIcon(itemColor),
                          title: 'Akun Privat',
                          titleColor: itemColor,
                          iconColor: itemColor,
                          chevronColor: chevronColor,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const AkunPrivatPage(),
                              ),
                            );
                          },
                        ),
                        _buildThinDivider(theme.dividerColor),
                        _buildSettingsItem(
                          customIcon: _buildActivityStatusIcon(itemColor),
                          title: 'Status Aktivitas',
                          titleColor: itemColor,
                          iconColor: itemColor,
                          chevronColor: chevronColor,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const StatusAktivitasPage(),
                              ),
                            );
                          },
                        ),
                        _buildThinDivider(theme.dividerColor),
                        _buildSettingsItem(
                          icon: Icons.block_flipped,
                          title: 'Diblokir',
                          titleColor: itemColor,
                          iconColor: itemColor,
                          chevronColor: chevronColor,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const DiblokirPage(),
                              ),
                            );
                          },
                        ),

                        // Pembatas Tebal Antar Bagian
                        _buildThickSectionDivider(theme.sectionDividerColor),

                        // ==========================================
                        // SEKSI 3: BANTUAN DAN INFO
                        // ==========================================
                        _buildSectionHeader(
                          'Bantuan dan Info',
                          sectionHeaderColor,
                        ),
                        _buildSettingsItem(
                          icon: Icons.headset_mic_outlined,
                          title: 'Pusat Bantuan',
                          titleColor: itemColor,
                          iconColor: itemColor,
                          chevronColor: chevronColor,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const PusatBantuanPage(),
                              ),
                            );
                          },
                        ),
                        _buildThinDivider(theme.dividerColor),
                        _buildSettingsItem(
                          icon: Icons.error_outline_rounded,
                          title: 'Laporkan Masalah',
                          titleColor: itemColor,
                          iconColor: itemColor,
                          chevronColor: chevronColor,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const LaporkanMasalahPage(),
                              ),
                            );
                          },
                        ),

                        // Pembatas Tebal Antar Bagian
                        _buildThickSectionDivider(theme.sectionDividerColor),

                        // ==========================================
                        // SEKSI 4: AKSI AKUN
                        // ==========================================
                        _buildSectionHeader('Aksi Akun', sectionHeaderColor),

                        // Kartu Profil Aktif dengan Border Rounded
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18.0,
                            vertical: 8.0,
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => showSwitchAccountSheet(
                                context,
                                activeUsername: displayName,
                                activeAvatarUrl: avatarUrl,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16.0,
                                  vertical: 12.0,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.cardBackgroundColor,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: const Color(0xFF82A86C).withValues(
                                      alpha: isDark ? 0.45 : 0.65,
                                    ),
                                    width: 1.4,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: isDark ? 0.24 : 0.05,
                                      ),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: QcumberColors.cucumberGreen,
                                          width: 1.3,
                                        ),
                                      ),
                                      child: ClipOval(
                                        child: avatarUrl.startsWith('http')
                                            ? Image.network(
                                                avatarUrl,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, _, _) => Icon(
                                                  Icons.person,
                                                  color: itemColor,
                                                ),
                                              )
                                            : Image.asset(
                                                avatarUrl,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, _, _) => Icon(
                                                  Icons.person,
                                                  color: itemColor,
                                                ),
                                              ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Text(
                                        displayName,
                                        style: GoogleFonts.poppins(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: itemColor,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      size: 16,
                                      color: chevronColor,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 8),

                        // Tombol Keluar
                        _buildSettingsItem(
                          icon: Icons.logout_rounded,
                          title: 'Keluar',
                          titleColor: itemColor,
                          iconColor: itemColor,
                          chevronColor: chevronColor,
                          showChevron: false,
                          onTap: () => showLogoutConfirmationDialog(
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
                          ),
                        ),

                        const SizedBox(height: 36),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Judul Seksi (Akun, Privasi, Bantuan dan Info, Aksi Akun)
  Widget _buildSectionHeader(String title, Color color) {
    return Padding(
      padding: const EdgeInsets.only(
        left: 20.0,
        right: 20.0,
        top: 16.0,
        bottom: 6.0,
      ),
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  /// Item Pengaturan (Ikon + Teks + Panah >)
  Widget _buildSettingsItem({
    IconData? icon,
    Widget? customIcon,
    required String title,
    required VoidCallback onTap,
    required Color titleColor,
    required Color iconColor,
    required Color chevronColor,
    bool showChevron = true,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        splashColor: QcumberColors.cucumberGreen.withValues(alpha: 0.15),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 14.0),
          child: Row(
            children: [
              customIcon ?? Icon(icon, size: 24, color: iconColor),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    color: titleColor,
                  ),
                ),
              ),
              if (showChevron)
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 15,
                  color: chevronColor,
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Ikon Akun Privat (Person outline dengan gembok kecil di sudut kanan bawah)
  Widget _buildPrivateAccountIcon(Color color) {
    return SizedBox(
      width: 24,
      height: 24,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            top: 0,
            child: Icon(Icons.person_outline_rounded, size: 22, color: color),
          ),
          Positioned(
            right: -2,
            bottom: -1,
            child: Icon(Icons.lock_outline_rounded, size: 12, color: color),
          ),
        ],
      ),
    );
  }

  /// Ikon Status Aktivitas (Person outline dengan indikator bulatan di sudut kanan bawah)
  Widget _buildActivityStatusIcon(Color color) {
    return SizedBox(
      width: 24,
      height: 24,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            top: 0,
            child: Icon(Icons.person_outline_rounded, size: 22, color: color),
          ),
          Positioned(
            right: 1,
            bottom: 2,
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          ),
        ],
      ),
    );
  }

  /// Garis pembatas tipis antar item dalam satu seksi
  Widget _buildThinDivider(Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Divider(height: 1, thickness: 1, color: color),
    );
  }

  /// Garis pembatas tebal antar seksi
  Widget _buildThickSectionDivider(Color color) {
    return Container(
      width: double.infinity,
      height: 8,
      margin: const EdgeInsets.symmetric(vertical: 10.0),
      color: color,
    );
  }
}
