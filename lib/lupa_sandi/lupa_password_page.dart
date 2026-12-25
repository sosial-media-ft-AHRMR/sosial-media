import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../firebase/auth_service.dart';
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
      setState(() => _isLoading = true);
      try {
        await AuthService.instance.sendPasswordResetEmail(value);
        if (!mounted) return;
        await _showResetEmailSentDialog(value);
      } on FirebaseAuthException catch (e) {
        if (!mounted) return;
        final msg = e.code == 'invalid-email'
            ? 'Format email tidak valid.'
            : (e.message ?? 'Gagal mengirim email reset password.');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: Colors.red),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Terjadi kesalahan: $e'),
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
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            const Icon(Icons.mark_email_read_rounded, color: _primaryGreen),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Cek Inbox Email Anda',
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: _primaryGreen,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Tautan reset kata sandi telah dikirim oleh Firebase ke:\n\n$email\n\nSilakan buka inbox (atau folder Spam) lalu klik tautan tersebut untuk membuat kata sandi baru.',
          style: GoogleFonts.poppins(fontSize: 13.5, color: Colors.black87),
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
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Gagal kirim ulang: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: Text(
              'Kirim Ulang',
              style: GoogleFonts.poppins(
                color: _primaryGreen,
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
    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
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
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: _primaryGreen,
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
                        color: _primaryGreen,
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
                          color: _primaryGreen,
                        ),
                        textAlign: TextAlign.center,
                      ),

                      const SizedBox(height: 10),

                      // Subjudul
                      Text(
                        _isPhoneMode
                            ? 'Silahkan masukkan nomor handphone anda untuk menerima nomor verifikasi.'
                            : 'Silahkan masukkan alamat email anda untuk menerima nomor verifikasi.',
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w400,
                          color: Colors.black87,
                          height: 1.45,
                        ),
                        textAlign: TextAlign.center,
                      ),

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
                          color: Colors.black87,
                        ),
                        decoration: InputDecoration(
                          hintText: _isPhoneMode
                              ? 'Masukkan nomor handphone anda'
                              : 'Masukkan email anda',
                          hintStyle: GoogleFonts.poppins(
                            fontSize: 14,
                            color: _hintTextColor,
                            fontWeight: FontWeight.w400,
                          ),
                          filled: true,
                          fillColor: _fieldFillColor,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: _primaryGreen,
                              width: 1.2,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: _primaryGreen,
                              width: 1.6,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Tautan Beralih "Coba cara lain"
                      GestureDetector(
                        onTap: () {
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
                            color: _primaryGreen,
                          ),
                        ),
                      ),

                      const SizedBox(height: 36),

                      // Tombol Stadium "Kirim"
                      SizedBox(
                        width: 250,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: _submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primaryGreen,
                            elevation: 0,
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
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

