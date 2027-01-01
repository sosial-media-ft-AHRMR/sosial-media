import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../firebase/auth_service.dart';
import '../mode_gelap_terang/theme_controller.dart';

/// Halaman Informasi Pribadi Qcumber
/// Mendukung Mode Gelap (hijau mint cerah di atas gradasi hijau-hitam) dan Mode Terang
class InformasiPribadiPage extends StatefulWidget {
  const InformasiPribadiPage({super.key});

  @override
  State<InformasiPribadiPage> createState() => _InformasiPribadiPageState();
}

class _InformasiPribadiPageState extends State<InformasiPribadiPage> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  String _currentEmail = 'mber@email.com';
  String _currentPhone = '+62 822 2222 2222';
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadFirebaseContactInfo();
  }

  Future<void> _loadFirebaseContactInfo() async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;

    setState(() {
      if ((user.email ?? '').trim().isNotEmpty) {
        _currentEmail = user.email!.trim();
      }
      if ((user.phoneNumber ?? '').trim().isNotEmpty) {
        _currentPhone = user.phoneNumber!.trim();
      } else {
        _currentPhone = 'Belum diatur';
      }
    });

    final profile = await AuthService.instance.getUserProfile(user.uid);
    if (!mounted || profile == null) return;

    final firestoreEmail = (profile['email'] ?? '').toString().trim();
    final firestorePhone = (profile['phone'] ?? '').toString().trim();
    setState(() {
      if (firestoreEmail.isNotEmpty) _currentEmail = firestoreEmail;
      if (firestorePhone.isNotEmpty) _currentPhone = firestorePhone;
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _saveContactInfo() async {
    if (_isSaving) return;
    final newEmail = _emailController.text.trim();
    final newPhone = _phoneController.text.trim();

    if (newEmail.isEmpty && newPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Silakan masukkan email atau nomor telepon baru',
            style: GoogleFonts.poppins(fontSize: 13, color: Colors.white),
          ),
          backgroundColor: const Color(0xFF165540),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    if (newEmail.isNotEmpty &&
        (!newEmail.contains('@') || !newEmail.contains('.'))) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Format email tidak valid.',
            style: GoogleFonts.poppins(fontSize: 13, color: Colors.white),
          ),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    final user = AuthService.instance.currentUser;
    bool emailVerificationSent = false;
    if (user != null) {
      setState(() => _isSaving = true);
      try {
        emailVerificationSent = await AuthService.instance.updateContactInfo(
          newEmail: newEmail.isNotEmpty ? newEmail : null,
          newPhone: newPhone.isNotEmpty ? newPhone : null,
        );
      } on FirebaseAuthException catch (e) {
        if (!mounted) return;
        setState(() => _isSaving = false);
        final msg = e.code == 'requires-recent-login'
            ? 'Silakan keluar dan login ulang sebelum mengganti email.'
            : (e.message ?? 'Gagal memperbarui info kontak.');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg, style: GoogleFonts.poppins(color: Colors.white)),
            backgroundColor: Colors.red,
          ),
        );
        return;
      } catch (e) {
        if (!mounted) return;
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gagal memperbarui info kontak: $e',
              style: GoogleFonts.poppins(color: Colors.white),
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }

    if (!mounted) return;
    setState(() {
      if (newEmail.isNotEmpty && !emailVerificationSent) {
        _currentEmail = newEmail;
      }
      if (newPhone.isNotEmpty) {
        _currentPhone = newPhone;
      }
    });

    _emailController.clear();
    _phoneController.clear();
    FocusScope.of(context).unfocus();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          emailVerificationSent
              ? 'Tautan verifikasi dikirim ke $newEmail & info kontak diperbarui!'
              : 'Info kontak berhasil diperbarui!',
          style: GoogleFonts.poppins(fontSize: 13, color: Colors.white),
        ),
        backgroundColor: const Color(0xFF165540),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final Color fgColor = theme.primaryTextColor;
    final Color subColor = theme.secondaryTextColor;
    final Color borderCol = isDark ? const Color(0xFF82A86C) : const Color(0xFF165540);
    final Color inputBg = isDark ? const Color(0xFF181E15) : Colors.white;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F140D) : Colors.white,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: theme.settingsGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 12),

                      // 1. Tombol Kembali (<) di Kiri Atas
                      Align(
                        alignment: Alignment.centerLeft,
                        child: GestureDetector(
                          onTap: () => Navigator.maybePop(context),
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            width: 36,
                            height: 36,
                            alignment: Alignment.centerLeft,
                            child: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: fgColor,
                              size: 22,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      // 2. Judul Besar Dua Baris: "Informasi\nPribadi"
                      Text(
                        'Informasi\nPribadi',
                        style: GoogleFonts.poppins(
                          fontSize: 32,
                          fontWeight: FontWeight.w700,
                          color: fgColor,
                          height: 1.15,
                          letterSpacing: -0.5,
                        ),
                      ),

                      const SizedBox(height: 12),

                      // 3. Deskripsi Privasi
                      Text(
                        'Hanya kamu yang bisa lihat ini. Digunakan untuk\nkeamanan, akses masuk, dan pemulihan profil',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w400,
                          color: subColor,
                          height: 1.45,
                        ),
                      ),

                      const SizedBox(height: 28),

                      // 4. Daftar Kontak Tersimpan dengan Border Atas & Bawah
                      Container(
                        decoration: BoxDecoration(
                          border: Border.symmetric(
                            horizontal: BorderSide(
                              color: borderCol,
                              width: 1.0,
                            ),
                          ),
                        ),
                        child: Column(
                          children: [
                            _buildContactRow(
                              icon: Icons.mail_outline_rounded,
                              value: _currentEmail,
                              fgColor: fgColor,
                              onTap: () {
                                _emailController.text = _currentEmail;
                              },
                            ),

                            Container(
                              height: 0.6,
                              margin: const EdgeInsets.symmetric(horizontal: 8),
                              color: borderCol.withValues(alpha: 0.35),
                            ),

                            _buildContactRow(
                              icon: Icons.phone_outlined,
                              value: _currentPhone,
                              fgColor: fgColor,
                              onTap: () {
                                _phoneController.text = _currentPhone;
                              },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 36),

                      // 5. Judul Bagian Formulir
                      Text(
                        'Tambah Info Kontak\nBaru',
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: fgColor,
                          height: 1.25,
                        ),
                      ),

                      const SizedBox(height: 18),

                      // 6. Form Field: "Tambahkan Email"
                      Text(
                        'Tambahkan Email',
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: fgColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 50,
                        decoration: BoxDecoration(
                          color: inputBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: borderCol,
                            width: 1.2,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Center(
                          child: TextField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: fgColor,
                              fontWeight: FontWeight.w500,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Masukkan Email',
                              hintStyle: GoogleFonts.poppins(
                                fontSize: 14,
                                color: subColor.withValues(alpha: 0.7),
                                fontWeight: FontWeight.w400,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      // 7. Form Field: "Tambahkan nomor telepon"
                      Text(
                        'Tambahkan nomor telepon',
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: fgColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 50,
                        decoration: BoxDecoration(
                          color: inputBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: borderCol,
                            width: 1.2,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Center(
                          child: TextField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: fgColor,
                              fontWeight: FontWeight.w500,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Masukkan nomor telepon',
                              hintStyle: GoogleFonts.poppins(
                                fontSize: 14,
                                color: subColor.withValues(alpha: 0.7),
                                fontWeight: FontWeight.w400,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 32),

                      // 8. Tombol "Tambah Info Kontak"
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _isSaving ? null : _saveContactInfo,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isDark
                                ? const Color(0xFF2B6F56)
                                : const Color(0xFF165540),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(26),
                            ),
                          ),
                          child: _isSaving
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  'Tambah Info Kontak',
                                  style: GoogleFonts.poppins(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ),

                      const SizedBox(height: 32),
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

  /// Baris item kontak tersimpan (Email / Telepon)
  Widget _buildContactRow({
    required IconData icon,
    required String value,
    required Color fgColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 8.0),
        child: Row(
          children: [
            Icon(
              icon,
              size: 24,
              color: fgColor,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: fgColor,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 26,
              color: fgColor,
            ),
          ],
        ),
      ),
    );
  }
}
