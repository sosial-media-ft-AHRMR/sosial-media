import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../firebase/auth_service.dart';
import '../mode_gelap_terang/theme_controller.dart';
import '../theme/qcumber_colors.dart';
import 'verifikasi_email_page.dart';

/// Halaman 1 Lupa Password sesuai desain Figma `figma/lupa sandi/Lupa password.png`
class LupaPasswordPage extends StatefulWidget {
  const LupaPasswordPage({super.key});

  @override
  State<LupaPasswordPage> createState() => _LupaPasswordPageState();
}

class _LupaPasswordPageState extends State<LupaPasswordPage> {
  final TextEditingController _inputController = TextEditingController();
  bool _isPhoneMode = false;
  bool _isLoading = false;

  static const Color _primaryGreen = Color(0xFF165540);
  static const Color _fieldFillColor = Color(0xFFEAF1E6);
  static const Color _hintTextColor = Color(0xFF7D9B71);

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  String _mapResetErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Format email tidak valid. Periksa kembali penulisan email anda.';
      case 'user-not-found':
        return 'Email tidak terdaftar. Pastikan email sudah dibuat di Qcumber.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Tunggu beberapa menit lalu coba lagi.';
      case 'network-request-failed':
        return 'Koneksi internet bermasalah. Periksa jaringan anda lalu coba lagi.';
      default:
        return e.message ?? 'Gagal mengirim email reset password.';
    }
  }

  Future<void> _submit() async {
    if (_isLoading) return;
    final value = _inputController.text.trim();
    if (value.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isPhoneMode
                ? 'Harap masukkan nomor handphone anda'
                : 'Harap masukkan alamat email anda',
            style: GoogleFonts.poppins(color: Colors.white),
          ),
          backgroundColor: _primaryGreen,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    if (!_isPhoneMode) {
      if (!value.contains('@') || !value.contains('.')) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Format email tidak valid. Contoh: nama@email.com',
              style: GoogleFonts.poppins(color: Colors.white),
            ),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
        return;
      }

      setState(() => _isLoading = true);
      try {
        await AuthService.instance.sendPasswordResetEmail(value);
        if (!mounted) return;
        await _showResetEmailSentDialog(value);
      } on FirebaseAuthException catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _mapResetErrorMessage(e),
              style: GoogleFonts.poppins(color: Colors.white),
            ),
            backgroundColor: Colors.red,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Terjadi kesalahan: $e',
              style: GoogleFonts.poppins(color: Colors.white),
            ),
            backgroundColor: Colors.red,
          ),
        );
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
      return;
    }

    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VerifikasiEmailPage(
          identifier: value,
          isPhone: _isPhoneMode,
        ),
      ),
    );
  }

  Future<void> _showResetEmailSentDialog(String email) async {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF181E15) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Icon(
              Icons.mark_email_read_rounded,
              color: isDark ? QcumberColors.limeGreen : _primaryGreen,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Cek Inbox Email Anda',
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: theme.primaryTextColor,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Tautan reset kata sandi telah dikirim oleh Firebase ke:\n\n$email\n\nSilakan buka inbox (atau folder Spam) lalu klik tautan tersebut untuk membuat kata sandi baru.',
          style: GoogleFonts.poppins(
            fontSize: 13.5,
            color: isDark ? theme.secondaryTextColor : Colors.black87,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              try {
                await AuthService.instance.sendPasswordResetEmail(email);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Email reset sandi dikirim ulang ke $email',
                      style: GoogleFonts.poppins(color: Colors.white),
                    ),
                    backgroundColor: _primaryGreen,
                  ),
                );
              } on FirebaseAuthException catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      _mapResetErrorMessage(e),
                      style: GoogleFonts.poppins(color: Colors.white),
                    ),
                    backgroundColor: Colors.red,
                  ),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Gagal kirim ulang: $e',
                      style: GoogleFonts.poppins(color: Colors.white),
                    ),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: Text(
              'Kirim Ulang',
              style: GoogleFonts.poppins(
                color: isDark ? QcumberColors.limeGreen : _primaryGreen,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryGreen,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: Text(
              'Kembali ke Login',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final titleColor = theme.primaryTextColor;
    final bodyColor = isDark ? theme.secondaryTextColor : Colors.black87;
    final fieldFill = isDark ? const Color(0xFF181E15) : _fieldFillColor;
    final borderColor = isDark ? const Color(0xFF82A86C) : _primaryGreen;
    final hintColor = isDark
        ? theme.secondaryTextColor.withValues(alpha: 0.72)
        : _hintTextColor;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F140D) : Colors.white,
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
                    Color(0xFFCFDEC7),
                    Color(0xFFF2F7EF),
                    Colors.white,
                  ],
                  stops: [0.0, 0.35, 0.7],
                ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Top Bar Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: titleColor,
                        size: 22,
                      ),
                      onPressed: () => Navigator.pop(context),
                      tooltip: 'Kembali',
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Lupa password',
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                  ],
                ),
              ),

              // Content Area
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 32.0),
                  child: Column(
                    children: [
                      const SizedBox(height: 36),

                      // Ilustrasi Gembok Lupa Password Sesuai Figma
                      Image.asset(
                        'assets/feed/icon_lupa_sandi_lock.png',
                        width: 128,
                        height: 160,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) => Container(
                          width: 128,
                          height: 160,
                          decoration: BoxDecoration(
                            color: _primaryGreen,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.lock_outline_rounded,
                              size: 80,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 40),

                      // Judul
                      Text(
                        _isPhoneMode ? 'Nomor Handphone' : 'Alamat email',
                        style: GoogleFonts.poppins(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                        ),
                        textAlign: TextAlign.center,
                      ),

                      const SizedBox(height: 10),

                      // Subjudul
                      Text(
                        _isPhoneMode
                            ? 'Silahkan masukkan nomor handphone anda untuk menerima nomor verifikasi.'
                            : 'Silahkan masukkan alamat email anda untuk menerima tautan reset kata sandi.',
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w400,
                          color: bodyColor,
                          height: 1.45,
                        ),
                        textAlign: TextAlign.center,
                      ),

                      if (_isPhoneMode) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.amber.withValues(alpha: 0.16)
                                : const Color(0xFFFFF8E1),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isDark
                                  ? Colors.amber.withValues(alpha: 0.5)
                                  : const Color(0xFFFFE082),
                            ),
                          ),
                          child: Text(
                            'Catatan: Reset via SMS belum aktif. Gunakan alamat email untuk menerima tautan reset asli dari Firebase.',
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              color: isDark
                                  ? Colors.amber.shade200
                                  : const Color(0xFF795548),
                              height: 1.35,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],

                      const SizedBox(height: 32),

                      // Input Field
                      TextField(
                        controller: _inputController,
                        keyboardType: _isPhoneMode
                            ? TextInputType.phone
                            : TextInputType.emailAddress,
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: isDark ? titleColor : Colors.black87,
                        ),
                        decoration: InputDecoration(
                          hintText: _isPhoneMode
                              ? 'Masukkan nomor handphone anda'
                              : 'Masukkan email anda',
                          hintStyle: GoogleFonts.poppins(
                            fontSize: 14,
                            color: hintColor,
                            fontWeight: FontWeight.w400,
                          ),
                          filled: true,
                          fillColor: fieldFill,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: borderColor,
                              width: 1.2,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: borderColor,
                              width: 1.6,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Tautan Beralih "Coba cara lain"
                      GestureDetector(
                        onTap: _isLoading
                            ? null
                            : () {
                                setState(() {
                                  _isPhoneMode = !_isPhoneMode;
                                  _inputController.clear();
                                });
                              },
                        child: Text(
                          'Coba cara lain',
                          style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: isDark
                                ? QcumberColors.limeGreen
                                : _primaryGreen,
                          ),
                        ),
                      ),

                      const SizedBox(height: 36),

                      // Tombol Stadium "Kirim"
                      SizedBox(
                        width: 250,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primaryGreen,
                            disabledBackgroundColor:
                                _primaryGreen.withValues(alpha: 0.7),
                            elevation: 0,
                            shape: const StadiumBorder(),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  'Kirim',
                                  style: GoogleFonts.poppins(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ),

                      const SizedBox(height: 40),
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
}

