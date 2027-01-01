import 'package:flutter/material.dart';
import 'package:sosial_media/firebase/auth_service.dart';
import 'package:sosial_media/main_scaffold.dart';
import 'package:sosial_media/mode_gelap_terang/theme_controller.dart';
import 'package:sosial_media/screens/login_screen.dart';
import 'package:sosial_media/theme/qcumber_colors.dart';

class DaftarBerhasilScreen extends StatelessWidget {
  const DaftarBerhasilScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    final displayName = (user?.displayName != null && user!.displayName!.isNotEmpty)
        ? user.displayName!
        : 'Pengguna Qcumber';

    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final accentTextColor = isDark ? QcumberColors.limeGreen : const Color(0xFF165540);
    final greetingColor = isDark ? theme.primaryTextColor : Colors.white;
    final subGreetingColor = isDark ? theme.secondaryTextColor : Colors.white;
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: isDark
              ? QcumberColors.darkModeGradient
              : const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF82A86C), // Hijau segar
                    Color(0xFFB3CEC9), // Mint lembut
                    Color(0xFFF8FBFA), // Putih bersih
                  ],
                  stops: [0.0, 0.45, 1.0],
                ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28.0, vertical: 28.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Pesan Sambutan Atas (Rata kiri & warna putih sesuai Figma)
                Padding(
                  padding: const EdgeInsets.only(top: 24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome to the circle,\n$displayName!',
                        textAlign: TextAlign.left,
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: greetingColor,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Akunmu udah siap. Yuk intip apa yang lagi seger dan rame hari ini',
                        textAlign: TextAlign.left,
                        style: TextStyle(
                          fontSize: 16,
                          color: subGreetingColor,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. Logo Qcumber Besar di Tengah (tanpa lingkaran centang sesuai Figma)
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/images/logo.png',
                        width: 175,
                        height: 175,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return const Icon(
                            Icons.eco_rounded,
                            size: 110,
                            color: Color(0xFF165540),
                          );
                        },
                      ),
                      Text(
                        'Qcumber',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: theme.primaryTextColor,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ],
                  ),
                ),

                // 3. Teks Aksi "Masuk ke Beranda" (sesuai Figma)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 24.0),
                    child: TextButton(
                      onPressed: () {
                        final target = AuthService.instance.currentUser != null
                            ? const MainScaffold()
                            : const LoginScreen();
                        Navigator.of(context).pushAndRemoveUntil(
                          PageRouteBuilder(
                            pageBuilder: (context, animation, secondaryAnimation) =>
                                target,
                            transitionsBuilder:
                                (context, animation, secondaryAnimation, child) {
                              return FadeTransition(opacity: animation, child: child);
                            },
                            transitionDuration: const Duration(milliseconds: 300),
                          ),
                          (route) => false,
                        );
                      },
                      child: Text(
                        'Masuk ke Beranda',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: accentTextColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
