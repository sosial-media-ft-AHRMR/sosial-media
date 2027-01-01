import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sosial_media/mode_gelap_terang/theme_controller.dart';
import 'package:sosial_media/screens/daftar_berhasil_screen.dart';
import 'package:sosial_media/firebase/notification_service.dart';
import 'package:sosial_media/services/api_service.dart';
import 'package:sosial_media/services/auth_service.dart';
import 'package:sosial_media/theme/qcumber_colors.dart';

class DaftarAkunScreen extends StatefulWidget {
  const DaftarAkunScreen({super.key});

  @override
  State<DaftarAkunScreen> createState() => _DaftarAkunScreenState();
}

class _DaftarAkunScreenState extends State<DaftarAkunScreen> {
  final TextEditingController _namaController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _namaController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    final nama = _namaController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirm = _confirmController.text;

    if (nama.isEmpty || email.isEmpty || password.isEmpty || confirm.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Harap isi semua kolom pendaftaran.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (password != confirm) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Konfirmasi kata sandi tidak cocok.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kata sandi minimal 6 karakter.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final credential = await AuthService.instance.registerWithEmail(
        name: nama,
        email: email,
        password: password,
      );

      final user = credential.user;
      if (user != null) {
        final fcmToken =
            await NotificationService.instance.getTokenSafe() ?? '';
        await ApiService.syncUser(
          uid: user.uid,
          name: nama,
          username: '@${nama.replaceAll(RegExp(r'\s+'), '').toLowerCase()}',
          email: email,
          fcmToken: fcmToken,
        );
      }

      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              const DaftarBerhasilScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 300),
        ),
      );
    } on FirebaseAuthException catch (e) {
      String message = 'Pendaftaran gagal: ${e.message}';
      if (e.code == 'email-already-in-use') {
        message = 'Email ini sudah terdaftar. Silakan login.';
      } else if (e.code == 'invalid-email') {
        message = 'Format email tidak valid.';
      } else if (e.code == 'weak-password') {
        message = 'Kata sandi terlalu lemah.';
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

  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final titleColor = theme.primaryTextColor;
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
                    Color(0xFF82A86C), // Hijau mentimun
                    Color(0xFFB3CEC9), // Mint lembut
                    Color(0xFFF8FBFA), // Putih bersih
                  ],
                  stops: [0.0, 0.45, 1.0],
                ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // 1. Tombol Kembali di Pojok Kiri Atas
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12.0, top: 4.0),
                  child: IconButton(
                    icon: Icon(
                      Icons.chevron_left_rounded,
                      size: 36,
                      color: titleColor,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ),

              // 2. Konten Form Pendaftaran (Scrollable)
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 40.0, vertical: 8.0),
                  child: Column(
                    children: [
                      // Logo & Judul Layar
                      Image.asset(
                        'assets/images/logo.png',
                        width: 90,
                        height: 90,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return Icon(
                            Icons.eco_rounded,
                            size: 70,
                            color: titleColor,
                          );
                        },
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Qcumber',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: titleColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Daftar Akun',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Input 1: Nama Lengkap
                      _inputGroup(
                        label: 'Masukkan nama lengkap',
                        controller: _namaController,
                        hint: 'Nama lengkap Anda',
                      ),

                      const SizedBox(height: 14),

                      // Input 2: Email
                      _inputGroup(
                        label: 'Masukkan Email',
                        controller: _emailController,
                        hint: 'nama@email.com',
                        keyboardType: TextInputType.emailAddress,
                      ),

                      const SizedBox(height: 14),

                      // Input 3: Password
                      _inputGroup(
                        label: 'Masukkan Password',
                        controller: _passwordController,
                        hint: '••••••••',
                        obscureText: true,
                      ),

                      const SizedBox(height: 14),

                      // Input 4: Konfirmasi Password
                      _inputGroup(
                        label: 'Konfirmasi Password',
                        controller: _confirmController,
                        hint: '••••••••',
                        obscureText: true,
                      ),

                      const SizedBox(height: 32),

                      // Tombol Buat Akun Utama
                      SizedBox(
                        width: 210,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _handleRegister,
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
                                  'Buat Akun',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                        ),
                      ),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _inputGroup({
    required String label,
    required TextEditingController controller,
    required String hint,
    bool obscureText = false,
    TextInputType keyboardType = TextInputType.text,
  }) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isDark ? theme.primaryTextColor : const Color(0xFF1E293B),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 48,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF181E15) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark ? const Color(0xFF82A86C) : const Color(0xFF85A498),
              width: 1.0,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          child: TextField(
            controller: controller,
            obscureText: obscureText,
            keyboardType: keyboardType,
            style: TextStyle(
              fontSize: 14,
              color: isDark ? theme.primaryTextColor : const Color(0xFF1E293B),
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(
                fontSize: 14,
                color: isDark
                    ? theme.secondaryTextColor.withValues(alpha: 0.72)
                    : const Color(0xFF94A3B8),
              ),
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ),
      ],
    );
  }
}
