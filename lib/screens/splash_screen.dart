import 'dart:async';
import 'package:flutter/material.dart';
import 'package:sosial_media/firebase/auth_service.dart';
import 'package:sosial_media/firebase/notification_service.dart';
import 'package:sosial_media/main_scaffold.dart';
import 'package:sosial_media/screens/login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  Timer? _timer;

  @override
  void initState() {
    super.initState();

    // Animasi Fade-In logo dan teks
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );

    _fadeController.forward();

    // Munculkan dialog izin notifikasi sistem HP saat aplikasi baru dibuka di splash screen
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.instance.requestNotificationPermission();
    });

    // Otomatis lanjut ke Beranda (jika sudah login) atau Halaman Login setelah 2.2 detik
    _timer = Timer(const Duration(milliseconds: 2200), () {
      _proceedFromSplash();
    });
  }

  Future<void> _proceedFromSplash() async {
    if (!mounted) return;
    _timer?.cancel();

    final user = AuthService.instance.currentUser;
    Widget targetScreen = const LoginScreen();
    if (user != null) {
      await AuthService.instance.restoreSessionProfile();
      if (!mounted) return;
      targetScreen = const MainScaffold();
    }

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => targetScreen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _proceedFromSplash, // Ketuk layar untuk langsung lanjut
        child: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF82A86C), // Hijau mentimun segar
                Color(0xFFB3CEC9), // Mint lembut
                Color(0xFFF8FBFA), // Putih bersih
              ],
              stops: [0.0, 0.52, 1.0],
            ),
          ),
          child: SafeArea(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const SizedBox(height: 40),
                  // Bagian Tengah: Logo & Nama Aplikasi
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/images/logo.png',
                        width: 200,
                        height: 200,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return const Icon(
                            Icons.eco_rounded,
                            size: 140,
                            color: Color(0xFF165540),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Qcumber',
                        style: TextStyle(
                          fontSize: 42,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF165540),
                          letterSpacing: -0.5,
                        ),
                      ),
                    ],
                  ),
                  // Bagian Bawah: Slogan
                  const Padding(
                    padding: EdgeInsets.only(bottom: 36.0),
                    child: Text(
                      'A fresh slice of life',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF1E4D3E),
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
