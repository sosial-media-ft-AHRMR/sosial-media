import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sosial_media/screens/daftar_akun_screen.dart';
import 'package:sosial_media/main_scaffold.dart';
import 'package:sosial_media/lupa_sandi/lupa_sandi.dart';
import 'package:sosial_media/mode_gelap_terang/theme_controller.dart';
import 'package:sosial_media/firebase/notification_service.dart';
import 'package:sosial_media/services/api_service.dart';
import 'package:sosial_media/services/auth_service.dart';
import 'package:sosial_media/theme/qcumber_colors.dart';
import 'package:sosial_media/widgets/apk_download_banner.dart';
import 'package:sosial_media/widgets/google_logo_icon.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  late AnimationController _animController;
  Timer? _startTimer;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1850),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _startTimer = Timer(const Duration(milliseconds: 220), () {
        if (mounted) {
          _animController.forward();
        }
      });
    });
  }

  @override
  void dispose() {
    _startTimer?.cancel();
    _animController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Helper animasi pelan dari bawah ke atas secara bertahap agar tampilan lebih estetik
  Widget _buildSlowRise({
    required Widget child,
    required double start,
    required double end,
    double offsetY = 42.0,
  }) {
    final fade = CurvedAnimation(
      parent: _animController,
      curve: Interval(start, end, curve: Curves.easeOut),
    );
    final slideCurve = CurvedAnimation(
      parent: _animController,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: _animController,
      child: FadeTransition(
        opacity: fade,
        child: child,
      ),
      builder: (context, animatedChild) {
        return Transform.translate(
          offset: Offset(0, offsetY * (1.0 - slideCurve.value)),
          child: animatedChild,
        );
      },
    );
  }

  Future<void> _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Harap masukkan email dan kata sandi.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final credential = await AuthService.instance.loginWithEmail(
        email: email,
        password: password,
      );

      final user = credential.user;
      if (user != null) {
        final displayName = (user.displayName != null && user.displayName!.trim().isNotEmpty)
            ? user.displayName!.trim()
            : email.split('@').first;
        final fcmToken =
            await NotificationService.instance.getTokenSafe() ?? '';
        await ApiService.syncUser(
          uid: user.uid,
          name: displayName,
          username: '@${displayName.replaceAll(RegExp(r'\s+'), '').toLowerCase()}',
          email: user.email ?? email,
          photoUrl: user.photoURL ?? '',
          fcmToken: fcmToken,
        );
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Login Berhasil! Membuka Beranda...'),
          duration: Duration(milliseconds: 800),
          backgroundColor: Color(0xFF165540),
        ),
      );
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              const MainScaffold(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 300),
        ),
      );
    } on FirebaseAuthException catch (e) {
      String message = 'Login gagal: ${e.message}';
      if (e.code == 'user-not-found' || e.code == 'wrong-password' || e.code == 'invalid-credential') {
        message = 'Email atau kata sandi salah.';
      } else if (e.code == 'invalid-email') {
        message = 'Format email tidak valid.';
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Terjadi kesalahan: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() => _isLoading = true);
    try {
      final credential = await AuthService.instance.signInWithGoogle();
      if (credential == null) {
        // User membatalkan
        return;
      }

      final user = credential.user;
      if (user != null) {
        final displayName = (user.displayName != null && user.displayName!.trim().isNotEmpty)
            ? user.displayName!.trim()
            : 'Pengguna Google';
        final fcmToken =
            await NotificationService.instance.getTokenSafe() ?? '';
        await ApiService.syncUser(
          uid: user.uid,
          name: displayName,
          username: '@${displayName.replaceAll(RegExp(r'\s+'), '').toLowerCase()}',
          email: user.email ?? '',
          photoUrl: user.photoURL ?? '',
          fcmToken: fcmToken,
        );
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Login Google Berhasil!'),
          duration: Duration(milliseconds: 800),
          backgroundColor: Color(0xFF165540),
        ),
      );
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              const MainScaffold(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 300),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal login Google: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _handleGoToRegister() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const DaftarAkunScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final titleColor = theme.primaryTextColor;
    final labelColor = isDark ? theme.primaryTextColor : const Color(0xFF1E1E1E);
    final fieldFill = isDark ? const Color(0xFF181E15) : Colors.white;
    final fieldBorder = isDark ? const Color(0xFF82A86C) : const Color(0xFF85A498);
    final inputTextColor = isDark ? theme.primaryTextColor : const Color(0xFF1E293B);
    final hintColor = isDark
        ? theme.secondaryTextColor.withValues(alpha: 0.72)
        : const Color(0xFF94A3B8);
    final mutedColor = isDark ? theme.secondaryTextColor : const Color(0xFF475569);
    final dividerColor = isDark
        ? const Color(0xFF82A86C).withValues(alpha: 0.45)
        : const Color(0xFF64748B);
    final accentLinkColor = isDark ? QcumberColors.limeGreen : const Color(0xFF419213);

    final content = Container(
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
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 40.0, vertical: 20.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 1. Logo & Judul Brand (animasi naik pelan)
                _buildSlowRise(
                  start: 0.0,
                  end: 0.62,
                  offsetY: 48.0,
                  child: Column(
                    children: [
                      Image.asset(
                        'assets/images/logo.png',
                        width: 165,
                        height: 165,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return Icon(
                            Icons.eco_rounded,
                            size: 110,
                            color: titleColor,
                          );
                        },
                      ),
                      Text(
                        'Qcumber',
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.bold,
                          color: titleColor,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                // 2-4. Input Email, Password & Lupa Password (animasi naik pelan menyusul)
                _buildSlowRise(
                  start: 0.14,
                  end: 0.76,
                  offsetY: 78.0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Masukkan Email',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: labelColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 50,
                        decoration: BoxDecoration(
                          color: fieldFill,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: fieldBorder,
                            width: 1.0,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        alignment: Alignment.center,
                        child: TextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          style: TextStyle(fontSize: 14, color: inputTextColor),
                          decoration: InputDecoration(
                            hintText: 'Email',
                            hintStyle: TextStyle(fontSize: 14, color: hintColor),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Masukkan Password',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: labelColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 50,
                        decoration: BoxDecoration(
                          color: fieldFill,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: fieldBorder,
                            width: 1.0,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _passwordController,
                                obscureText: _obscurePassword,
                                style: TextStyle(fontSize: 14, color: inputTextColor),
                                decoration: InputDecoration(
                                  hintText: 'Password',
                                  hintStyle: TextStyle(fontSize: 14, color: hintColor),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: Icon(
                                _obscurePassword ? Icons.visibility_off : Icons.visibility,
                                color: mutedColor,
                                size: 20,
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                            ),
                          ],
                        ),
                      ),

                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const LupaPasswordPage(),
                              ),
                            );
                          },
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            'Lupa Password',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: accentLinkColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                  const SizedBox(height: 20),

                  // 5-6. Tombol Masuk & Pemisah (animasi naik pelan)
                  _buildSlowRise(
                    start: 0.28,
                    end: 0.88,
                    offsetY: 108.0,
                    child: Column(
                      children: [
                        SizedBox(
                          width: 210,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _handleLogin,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF165540),
                              foregroundColor: Colors.white,
                              elevation: 3,
                              shadowColor: const Color(0xFF165540).withValues(alpha: 0.4),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: _isLoading
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : const Text(
                                    'Masuk',
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                          ),
                        ),

                        const SizedBox(height: 36),

                        Row(
                          children: [
                            Expanded(
                              child: Divider(color: dividerColor, thickness: 1),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12.0),
                              child: Text(
                                'Atau login dengan',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: mutedColor,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Divider(color: dividerColor, thickness: 1),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // 7-8. Tombol Sosial Login & Tautan Daftar Akun (animasi naik pelan)
                  _buildSlowRise(
                    start: 0.40,
                    end: 1.0,
                    offsetY: 138.0,
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Google Icon (4 warna resmi)
                            _socialButton(
                              child: const GoogleLogoIcon(size: 34),
                              onTap: _isLoading ? () {} : _handleGoogleSignIn,
                            ),
                            const SizedBox(width: 24),
                            // Apple Icon
                            _socialButton(
                              child: Icon(
                                Icons.apple,
                                size: 36,
                                color: isDark ? titleColor : Colors.black,
                              ),
                              onTap: () => _showComingSoon('Apple'),
                            ),
                            const SizedBox(width: 28),
                            // Smartphone Icon
                            _socialButton(
                              child: Icon(
                                Icons.smartphone,
                                size: 32,
                                color: isDark ? titleColor : Colors.black87,
                              ),
                              onTap: () => _showComingSoon('Nomor HP'),
                            ),
                          ],
                        ),

                        const SizedBox(height: 36),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Belum punya akun? ',
                              style: TextStyle(
                                fontSize: 14,
                                color: isDark ? mutedColor : const Color(0xFF334155),
                              ),
                            ),
                            GestureDetector(
                              onTap: _handleGoToRegister,
                              child: Text(
                                'Daftar',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: accentLinkColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (kIsWeb) ...[
                    const SizedBox(height: 16),
                    const ApkDownloadBanner(),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
          ),
        ),
    );

    if (kIsWeb) {
      return Scaffold(
        backgroundColor: isDark ? const Color(0xFF1A1D16) : const Color(0xFFE7EEE2),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430, maxHeight: 880),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: content,
            ),
          ),
        ),
      );
    }

    return Scaffold(body: content);
  }

  void _showComingSoon(String provider) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Login melalui $provider segera hadir'),
        backgroundColor: const Color(0xFF165540),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _socialButton({required Widget child, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        width: 48,
        height: 48,
        child: Center(child: child),
      ),
    );
  }
}
