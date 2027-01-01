import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../mode_gelap_terang/theme_controller.dart';
import 'membuat_postingan.dart';
import 'membuat_story.dart';

/// Halaman Pemilih Media "New Slice"
/// - Meminta izin akses galeri saat halaman dibuka lalu menampilkan foto asli galeri HP
/// - Area kamera atas berlatar putih polos secara default dengan tombol "Buka Kamera"
/// - Menekan "Buka Kamera" meminta izin kamera terlebih dahulu lalu membuka kamera HP
class NewSlicePage extends StatefulWidget {
  final String initialMode; // 'cerita' atau 'postingan'

  const NewSlicePage({
    super.key,
    this.initialMode = 'postingan',
  });

  @override
  State<NewSlicePage> createState() => _NewSlicePageState();
}

class _NewSlicePageState extends State<NewSlicePage> {
  static const MethodChannel _mediaChannel =
      MethodChannel('qcumber/media_permissions');

  late String _selectedMode;
  int _selectedPhotoIndex = -1;
  bool _isLoadingGallery = true;
  bool _galleryPermissionGranted = false;
  final ImagePicker _picker = ImagePicker();

  final List<String> _galleryPhotos = [];

  @override
  void initState() {
    super.initState();
    _selectedMode = widget.initialMode;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _requestAndLoadGallery();
    });
  }

  Future<bool> _requestGalleryPermission() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      final granted =
          await _mediaChannel.invokeMethod<bool>('requestGalleryPermission');
      return granted == true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> _requestCameraPermission() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      final granted =
          await _mediaChannel.invokeMethod<bool>('requestCameraPermission');
      return granted == true;
    } catch (_) {
      return true;
    }
  }

  Future<void> _requestAndLoadGallery() async {
    if (!mounted) return;
    setState(() => _isLoadingGallery = true);

    final granted = await _requestGalleryPermission();
    if (!mounted) return;

    if (!granted) {
      setState(() {
        _galleryPermissionGranted = false;
        _isLoadingGallery = false;
      });
      return;
    }

    List<String> loaded = [];
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final raw = await _mediaChannel.invokeListMethod<String>(
          'loadGalleryImages',
          {'limit': 90},
        );
        if (raw != null) {
          loaded = raw.where((p) => p.trim().isNotEmpty).toList();
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _galleryPermissionGranted = true;
      _galleryPhotos
        ..clear()
        ..addAll(loaded);
      if (_selectedPhotoIndex >= _galleryPhotos.length) {
        _selectedPhotoIndex = -1;
      }
      _isLoadingGallery = false;
    });
  }

  void _showPermissionDeniedSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: Colors.redAccent,
        action: SnackBarAction(
          label: 'Pengaturan',
          textColor: Colors.white,
          onPressed: () => Geolocator.openAppSettings(),
        ),
      ),
    );
  }

  /// Meminta izin kamera lalu membuka kamera perangkat secara langsung
  Future<void> _openCamera() async {
    final granted = await _requestCameraPermission();
    if (!mounted) return;
    if (!granted) {
      _showPermissionDeniedSnack(
        'Izin kamera ditolak. Aktifkan izin kamera di Pengaturan.',
      );
      return;
    }

    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 65,
      );
      if (photo != null && mounted) {
        setState(() {
          _galleryPhotos.insert(0, photo.path);
          _selectedPhotoIndex = 0;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Tidak dapat membuka kamera: $e',
              style: const TextStyle(color: Colors.white),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  /// Meminta izin galeri lalu membuka pemilih galeri perangkat HP
  Future<void> _openGallery() async {
    final granted = await _requestGalleryPermission();
    if (!mounted) return;
    if (!granted) {
      _showPermissionDeniedSnack(
        'Izin galeri ditolak. Aktifkan izin foto di Pengaturan.',
      );
      return;
    }

    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 65,
      );
      if (image != null && mounted) {
        setState(() {
          _galleryPermissionGranted = true;
          _galleryPhotos.insert(0, image.path);
          _selectedPhotoIndex = 0;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Tidak dapat membuka galeri: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _proceedToNext() {
    if (_selectedPhotoIndex < 0 ||
        _selectedPhotoIndex >= _galleryPhotos.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Pilih foto dari galeri atau ambil foto dengan kamera terlebih dahulu.',
          ),
          backgroundColor: Color(0xFF165540),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    final selectedImage = _galleryPhotos[_selectedPhotoIndex];
    if (_selectedMode == 'cerita') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => StoryPreviewPage(imagePath: selectedImage),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => CreatePostPage(imagePath: selectedImage),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final Color softBtnBg = theme.softSurfaceColor;
    final Color fgColor = theme.primaryTextColor;
    final hasSelectedPhoto =
        _selectedPhotoIndex >= 0 && _selectedPhotoIndex < _galleryPhotos.length;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF10140E) : Colors.white,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: theme.pageGradient,
        ),
        child: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Column(
                children: [
                  // 1. Bilah Atas: Tombol X, Judul "New Slice", Tombol >
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18.0,
                      vertical: 10.0,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Tombol Tutup (X)
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: softBtnBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.close_rounded,
                              color: fgColor,
                              size: 22,
                            ),
                          ),
                        ),

                        // Judul "New Slice"
                        Text(
                          'New Slice',
                          style: GoogleFonts.poppins(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: fgColor,
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.12),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                        ),

                        // Tombol Lanjut (>)
                        GestureDetector(
                          onTap: _proceedToNext,
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: softBtnBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.arrow_forward_ios_rounded,
                              color: fgColor,
                              size: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 2. Area Kamera Atas (Latar putih polos secara default + tombol Buka Kamera)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18.0,
                      vertical: 8.0,
                    ),
                    child: GestureDetector(
                      onTap: _openCamera,
                      child: Container(
                        width: double.infinity,
                        height: 190,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF536744)
                                : const Color(0xFFB5D4A2),
                            width: 1.5,
                          ),
                        ),
                        child: Stack(
                          children: [
                            // Hanya tampilkan foto jika pengguna sudah memilih atau memotret
                            if (hasSelectedPhoto)
                              Positioned.fill(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: _buildImageTile(
                                    _galleryPhotos[_selectedPhotoIndex],
                                  ),
                                ),
                              ),

                            // Tombol Buka Kamera
                            Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF165540)
                                      .withValues(alpha: 0.92),
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.18),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.camera_alt_rounded,
                                      size: 22,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Buka Kamera',
                                      style: GoogleFonts.poppins(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // 3. Lembar Galeri Foto 3 Kolom (langsung dari Galeri HP)
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: theme.cardBackgroundColor,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(24),
                        ),
                      ),
                      child: Column(
                        children: [
                          // Header Galeri Foto dengan Tombol "Buka Galeri HP"
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'Galeri',
                                      style: GoogleFonts.poppins(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: fgColor,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.arrow_drop_down_rounded,
                                      color: fgColor,
                                      size: 24,
                                    ),
                                  ],
                                ),
                                GestureDetector(
                                  onTap: _openGallery,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: softBtnBg,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isDark
                                            ? const Color(0xFF536744)
                                            : const Color(0xFFB5D4A2),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.photo_library_outlined,
                                          size: 16,
                                          color: fgColor,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Buka Galeri HP',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: fgColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Grid Galeri Foto Asli HP
                          Expanded(
                            child: _buildGalleryBody(theme, fgColor),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // 4. Kapsul Toggle Mengambang di Bawah: "cerita" | "postingan"
              Positioned(
                bottom: MediaQuery.of(context).padding.bottom + 16,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: (isDark
                              ? const Color(0xFF283322)
                              : const Color(0xFFA5C996))
                          .withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.16),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Tombol Mode Cerita
                        GestureDetector(
                          onTap: () {
                            setState(() => _selectedMode = 'cerita');
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: _selectedMode == 'cerita'
                                  ? (isDark
                                      ? const Color(0xFF81A66B)
                                      : const Color(0xFFDEEBCE))
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: _selectedMode == 'cerita'
                                  ? [
                                      BoxShadow(
                                        color:
                                            Colors.black.withValues(alpha: 0.08),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1),
                                      ),
                                    ]
                                  : [],
                            ),
                            child: Text(
                              'cerita',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: _selectedMode == 'cerita'
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF165540),
                              ),
                            ),
                          ),
                        ),

                        // Tombol Mode Postingan
                        GestureDetector(
                          onTap: () {
                            setState(() => _selectedMode = 'postingan');
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: _selectedMode == 'postingan'
                                  ? (isDark
                                      ? const Color(0xFF81A66B)
                                      : const Color(0xFFDEEBCE))
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: _selectedMode == 'postingan'
                                  ? [
                                      BoxShadow(
                                        color:
                                            Colors.black.withValues(alpha: 0.08),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1),
                                      ),
                                    ]
                                  : [],
                            ),
                            child: Text(
                              'postingan',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: _selectedMode == 'postingan'
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF165540),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGalleryBody(ThemeController theme, Color fgColor) {
    if (_isLoadingGallery) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF165540)),
      );
    }

    if (!_galleryPermissionGranted) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 90),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.photo_library_outlined,
                size: 46,
                color: theme.secondaryTextColor,
              ),
              const SizedBox(height: 12),
              Text(
                'Izinkan akses galeri HP untuk menampilkan foto Anda di sini.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  color: theme.secondaryTextColor,
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: _requestAndLoadGallery,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF165540),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: Text(
                  'Izinkan Akses Galeri',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => Geolocator.openAppSettings(),
                child: Text(
                  'Buka Pengaturan Aplikasi',
                  style: GoogleFonts.poppins(fontSize: 12, color: fgColor),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_galleryPhotos.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 90),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.image_not_supported_outlined,
                size: 46,
                color: theme.secondaryTextColor,
              ),
              const SizedBox(height: 10),
              Text(
                'Belum ada foto ditemukan di galeri.\nKetuk "Buka Galeri HP" atau "Buka Kamera".',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  color: theme.secondaryTextColor,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: GridView.builder(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 80),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 6,
          mainAxisSpacing: 6,
          childAspectRatio: 1.0,
        ),
        itemCount: _galleryPhotos.length,
        itemBuilder: (context, index) {
          final photoPath = _galleryPhotos[index];
          final isSelected = _selectedPhotoIndex == index;

          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedPhotoIndex = index;
              });
            },
            child: Stack(
              children: [
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      color: const Color(0xFFDEEBCE),
                      child: _buildImageTile(photoPath),
                    ),
                  ),
                ),
                if (isSelected)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: const Color(0xFF165540),
                          width: 3.5,
                        ),
                        color: Colors.black.withValues(alpha: 0.15),
                      ),
                      child: const Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: EdgeInsets.all(4.0),
                          child: Icon(
                            Icons.check_circle_rounded,
                            color: Color(0xFF165540),
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildImageTile(String photoPath) {
    if (photoPath.startsWith('assets/')) {
      return Image.asset(
        photoPath,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => const Center(
          child: Icon(
            Icons.image_outlined,
            size: 32,
            color: Color(0xFF165540),
          ),
        ),
      );
    }
    return Image.file(
      File(photoPath),
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => const Center(
        child: Icon(
          Icons.image_outlined,
          size: 32,
          color: Color(0xFF165540),
        ),
      ),
    );
  }
}
