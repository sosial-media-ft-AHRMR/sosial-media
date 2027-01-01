import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../mode_gelap_terang/theme_controller.dart';
import '../services/api_service.dart';
import '../theme/qcumber_colors.dart';

/// Halaman Edit Profil Sesuai 99% dengan Desain Figma Edit Profil.png
/// Fitur:
/// - Cover foto arsitektur dengan tombol kembali (<) dan tombol ganti cover
/// - Avatar bulat tengah dengan tombol edit foto kamera di pojok kanan bawah
/// - Tampilan nama pengguna dengan ikon pensil dan garis bawah hijau
/// - Kolom edit Username dengan kotak rounded hijau sage dan ikon pensil
/// - Kolom edit Biografi dengan kotak rounded hijau sage dan ikon pensil
/// - Kolom edit Email dengan kotak rounded hijau sage dan ikon pensil
/// - Kolom edit Alamat dengan kotak rounded hijau sage dan ikon pensil
/// - Tombol "Simpan Perubahan" solid hijau tua (#165540)
class EditProfilePage extends StatefulWidget {
  final String initialName;
  final String initialUsername;
  final String initialBio;
  final String initialEmail;
  final String initialAlamat;
  final String avatarUrl;
  final String coverUrl;

  const EditProfilePage({
    super.key,
    this.initialName = 'Pengguna Qcumber',
    this.initialUsername = '@pengguna',
    this.initialBio = '',
    this.initialEmail = '',
    this.initialAlamat = '',
    this.avatarUrl = '',
    this.coverUrl = '',
  });

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late TextEditingController _nameController;
  late TextEditingController _usernameController;
  late TextEditingController _bioController;
  late TextEditingController _emailController;
  late TextEditingController _alamatController;
  late String _avatarPath;
  late String _coverPath;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _usernameController = TextEditingController(text: widget.initialUsername);
    _bioController = TextEditingController(text: widget.initialBio);
    _emailController = TextEditingController(text: widget.initialEmail);
    _alamatController = TextEditingController(text: widget.initialAlamat);
    _avatarPath = widget.avatarUrl;
    _coverPath = widget.coverUrl;
  }

  Widget _buildImage(String path, {required Widget fallback}) {
    if (path.startsWith('data:image/')) {
      try {
        final commaIdx = path.indexOf(',');
        final b64 = commaIdx >= 0 ? path.substring(commaIdx + 1) : path;
        return Image.memory(
          base64Decode(b64),
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => fallback,
        );
      } catch (_) {
        return fallback;
      }
    }
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return Image.network(
        path,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    }
    if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    }
    return Image.file(
      File(path),
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => fallback,
    );
  }

  Future<void> _pickImage({
    required bool isCover,
    required ImageSource source,
  }) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        maxWidth: isCover ? 960 : 480,
        maxHeight: isCover ? 540 : 480,
        imageQuality: isCover ? 55 : 60,
      );
      if (picked != null && mounted) {
        final bytes = await picked.readAsBytes();
        if (bytes.length > 450 * 1024) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Ukuran foto melebihi batas 450 KB setelah kompresi. Silakan pilih foto lain yang lebih ringan.',
                style: TextStyle(color: Colors.white),
              ),
              backgroundColor: Colors.redAccent,
            ),
          );
          return;
        }
        final resolved = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        if (!mounted) return;
        setState(() {
          if (isCover) {
            _coverPath = resolved;
          } else {
            _avatarPath = resolved;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Tidak dapat mengambil gambar: $e',
              style: const TextStyle(color: Colors.white),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _showImageSourceSheet({required bool isCover}) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final bgColor = isDark ? const Color(0xFF181E15) : const Color(0xFFE9F1E4);
    final textColor = theme.primaryTextColor;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: (isDark
                            ? QcumberColors.lightSage
                            : const Color(0xFF82A86C))
                        .withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                isCover ? 'Ganti Foto Sampul' : 'Ganti Foto Profil',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.photo_library_outlined, color: textColor),
                title: Text(
                  'Pilih dari Galeri',
                  style: GoogleFonts.poppins(color: textColor, fontSize: 14),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(isCover: isCover, source: ImageSource.gallery);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.camera_alt_outlined, color: textColor),
                title: Text(
                  'Ambil Foto Kamera',
                  style: GoogleFonts.poppins(color: textColor, fontSize: 14),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(isCover: isCover, source: ImageSource.camera);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    _emailController.dispose();
    _alamatController.dispose();
    super.dispose();
  }

  Future<void> _saveChanges() async {
    final name = _nameController.text.trim();
    final handle = _usernameController.text.trim();
    final bio = _bioController.text.trim();
    final email = _emailController.text.trim();
    final alamat = _alamatController.text.trim();

    final updatedData = {
      'name': name,
      'username': name,
      'handle': handle,
      'bio': bio,
      'email': email,
      'alamat': alamat,
      'avatarUrl': _avatarPath,
      'coverUrl': _coverPath,
    };

    // Simpan profil & foto base64 langsung ke Cloud Firestore agar tampil di semua perangkat teman
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          if (name.isNotEmpty) 'name': name,
          if (handle.isNotEmpty) 'username': handle,
          'bio': bio,
          if (_avatarPath.isNotEmpty) 'photoUrl': _avatarPath,
          if (_coverPath.isNotEmpty) 'coverUrl': _coverPath,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (_) {}

    ApiService.updateProfile(
      name: name,
      username: handle,
      bio: bio,
      photoUrl: _avatarPath,
      email: email,
      alamat: alamat,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Perubahan profil berhasil disimpan!'),
        backgroundColor: Color(0xFF165540),
        duration: Duration(seconds: 1),
      ),
    );

    Navigator.pop(context, updatedData);
  }

  Widget _buildFormField({
    required String label,
    required TextEditingController controller,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
  }) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final Color fgColor = theme.primaryTextColor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 16.5,
            fontWeight: FontWeight.w700,
            color: fgColor,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF181E15) : const Color(0xFFE5EFE2),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDark ? const Color(0xFF82A86C) : const Color(0xFF165540),
              width: 1.2,
            ),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: 14,
            vertical: maxLines > 1 ? 10 : 0,
          ),
          height: maxLines > 1 ? null : 48,
          child: Row(
            crossAxisAlignment: maxLines > 1 ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  maxLines: maxLines,
                  keyboardType: keyboardType,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: fgColor,
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(top: maxLines > 1 ? 2.0 : 0),
                child: Icon(
                  Icons.edit_outlined,
                  size: 19,
                  color: fgColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeController.instance.isDarkMode;
    final sheetColor = isDark ? const Color(0xFF25281E) : Colors.white;
    return Scaffold(
      backgroundColor: sheetColor,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: isDark
              ? QcumberColors.darkModeGradient
              : QcumberColors.pageBackgroundGradient,
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            children: [
              // 1. Cover Photo Banner & Avatar Tengah
              SizedBox(
                height: 250,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    // Cover Photo Banner
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: 185,
                      child: _buildImage(
                        _coverPath,
                        fallback: Container(
                          color: const Color(0xFF222B27),
                        ),
                      ),
                    ),

                    // Gradien di atas cover
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: 185,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.5),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Tombol Kembali (<) di kiri atas
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 8,
                      left: 16,
                      child: GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.35),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    ),

                    // Tombol Edit Cover di kanan atas
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 8,
                      right: 16,
                      child: GestureDetector(
                        onTap: () => _showImageSourceSheet(isCover: true),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.add_photo_alternate_outlined,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),

                    // Kontainer Lengkung
                    Positioned(
                      top: 175,
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF25281E) : Colors.white,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(28),
                          ),
                        ),
                      ),
                    ),

                    // Avatar Bulat Tengah dengan Tombol Kamera
                    Positioned(
                      top: 125,
                      child: Stack(
                        children: [
                          Container(
                            width: 102,
                            height: 102,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 4),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.15),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: _buildImage(
                                _avatarPath,
                                fallback: Container(
                                  color: const Color(0xFFDEEBCE),
                                  child: const Icon(
                                    Icons.person,
                                    size: 54,
                                    color: Color(0xFF165540),
                                  ),
                                ),
                              ),
                            ),
                          ),

                          // Tombol Edit Avatar Kamera
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: GestureDetector(
                              onTap: () => _showImageSourceSheet(isCover: false),
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF165540),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.2),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.camera_alt_outlined,
                                  color: Colors.white,
                                  size: 15,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Konten Formulir Edit Profil (Nama, Username, Biografi sesuai Figma)
              Container(
                width: double.infinity,
                color: isDark ? const Color(0xFF0F140D) : Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const SizedBox(height: 8),

                    // Nama Pengguna + Ikon Pensil (bisa diedit langsung)
                    IntrinsicWidth(
                      child: Column(
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 240),
                                child: IntrinsicWidth(
                                  child: TextField(
                                    controller: _nameController,
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.poppins(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w700,
                                      color: ThemeController.instance.primaryTextColor,
                                      letterSpacing: -0.3,
                                    ),
                                    decoration: const InputDecoration(
                                      border: InputBorder.none,
                                      isDense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                Icons.edit_outlined,
                                color: ThemeController.instance.primaryTextColor,
                                size: 20,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Container(
                            height: 2,
                            color: const Color(0xFF2C7769),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),

                    // Kolom 1: Username
                    _buildFormField(
                      label: 'Username',
                      controller: _usernameController,
                    ),

                    const SizedBox(height: 18),

                    // Kolom 2: Biografi
                    _buildFormField(
                      label: 'Biografi',
                      controller: _bioController,
                      maxLines: 2,
                    ),

                    const SizedBox(height: 36),

                    // Tombol Simpan Perubahan
                    SizedBox(
                      height: 44,
                      child: ElevatedButton(
                        onPressed: _saveChanges,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF165540),
                          foregroundColor: Colors.white,
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 32,
                            vertical: 10,
                          ),
                        ),
                        child: Text(
                          'Simpan Perubahan',
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
