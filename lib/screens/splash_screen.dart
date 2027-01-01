import 'dart:async';
import 'package:flutter/material.dart';
import 'package:sosial_media/screens/login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _logoFadeAnimation;
  late Animation<double> _logoRiseCurve;
  late Animation<double> _taglineFadeAnimation;
  late Animation<double> _taglineRiseCurve;
  Timer? _startTimer;
  Timer? _timer;

  @override
  void initState() {
    super.initState();

    // Animasi halus & jelas dari bawah ke atas (slow bottom-to-top) pada logo & slogan
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    _logoFadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.0, 0.72, curve: Curves.easeOut),
    );
    _logoRiseCurve = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.0, 0.80, curve: Curves.easeOutCubic),
    );

    _taglineFadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.22, 0.92, curve: Curves.easeOut),
    );
    _taglineRiseCurve = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.22, 1.0, curve: Curves.easeOutCubic),
    );

    // Tunggu frame pertama selesai digambar di layar agar animasi tidak terlewati saat startup
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _startTimer = Timer(const Duration(milliseconds: 180), () {
        if (mounted) {
          _animController.forward();
        }
      });
      _timer = Timer(const Duration(milliseconds: 3000), () {
        _goToLogin();
      });
    });
  }

  void _goToLogin() {
    if (!mounted) return;
    _startTimer?.cancel();
    _timer?.cancel();
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const LoginScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final slide = Tween<Offset>(
            begin: const Offset(0.0, 0.22),
            end: Offset.zero,
          ).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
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
        transitionDuration: const Duration(milliseconds: 900),
      ),
    );
  }

  @override
  void dispose() {
    _startTimer?.cancel();
    _timer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _goToLogin, // Ketuk layar untuk langsung lanjut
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
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SizedBox(height: 40),
                // Bagian Tengah: Logo & Nama Aplikasi (animasi naik pelan dari bawah ke atas)
                AnimatedBuilder(
                  animation: _animController,
                  builder: (context, animatedChild) {
                    return Transform.translate(
                      offset: Offset(0, 140.0 * (1.0 - _logoRiseCurve.value)),
                      child: animatedChild,
                    );
                  },
                  child: FadeTransition(
                    opacity: _logoFadeAnimation,
                    child: Column(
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
                  ),
                ),
                // Bagian Bawah: Slogan (animasi naik pelan menyusul)
                AnimatedBuilder(
                  animation: _animController,
                  builder: (context, animatedChild) {
                    return Transform.translate(
                      offset: Offset(0, 180.0 * (1.0 - _taglineRiseCurve.value)),
                      child: animatedChild,
                    );
                  },
                  child: FadeTransition(
                    opacity: _taglineFadeAnimation,
                    child: const Padding(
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
