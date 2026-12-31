import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../mode_gelap_terang/theme_controller.dart';
import '../models/post_item.dart';
import '../widgets/location_picker_page.dart';

/// Halaman Buat Postingan Baru Sesuai 100% dengan Figma Create Post.png
/// Fitur:
/// - Judul "Create Slice" dengan gradasi latar belakang resmi Qcumber
/// - Pratinjau carousel foto postingan yang dipilih
/// - Input caption fleksibel ("Tambahkan caption...")
/// - Tombol cepat tagar (#) dan sebutan (@)
/// - Pemilihan lokasi dengan deretan chip negara/kota
/// - Pengaturan privasi interaktif (Nonaktifkan komentar & Jangan bagikan)
/// - Tombol "Mulai Awal" (reset) dan "Posting" (unggah ke feed)
class CreatePostPage extends StatefulWidget {
  final String imagePath;

  const CreatePostPage({
    super.key,
    this.imagePath = 'assets/feed/cake_swan.png',
  });

  @override
  State<CreatePostPage> createState() => _CreatePostPageState();
}

class _CreatePostPageState extends State<CreatePostPage> {
  final TextEditingController _captionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  late List<String> _photos;
  String? _selectedLocation;
  double? _selectedLatitude;
  double? _selectedLongitude;
  bool _disableComments = false;
  bool _preventShare = false;

  final List<String> _locations = [
    'Afghanistan',
    'Aljazair',
    'Australia',
    'Belanda',
    'Cina',
    'Indonesia',
    'New York',
    'Seoul',
  ];

  @override
  void initState() {
    super.initState();
    _photos = [widget.imagePath];
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _pickAdditionalPhoto() async {
    final theme = ThemeController.instance;
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.cardBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Pilih Sumber Foto Tambahan',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: theme.primaryTextColor,
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: Icon(Icons.camera_alt_outlined, color: theme.primaryTextColor),
                title: Text(
                  'Kamera',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: theme.primaryTextColor,
                  ),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  final photo = await _picker.pickImage(
                    source: ImageSource.camera,
                    maxWidth: 1080,
                    maxHeight: 1080,
                    imageQuality: 65,
                  );
                  if (photo != null) {
                    final bytes = await photo.readAsBytes();
                    final encoded = bytes.length <= 650 * 1024
                        ? 'data:image/jpeg;base64,${base64Encode(bytes)}'
                        : photo.path;
                    if (mounted) {
                      setState(() => _photos.add(encoded));
                    }
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.photo_library_outlined, color: theme.primaryTextColor),
                title: Text(
                  'Galeri HP',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: theme.primaryTextColor,
                  ),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  final photo = await _picker.pickImage(
                    source: ImageSource.gallery,
                    maxWidth: 1080,
                    maxHeight: 1080,
                    imageQuality: 65,
                  );
                  if (photo != null) {
                    final bytes = await photo.readAsBytes();
                    final encoded = bytes.length <= 650 * 1024
                        ? 'data:image/jpeg;base64,${base64Encode(bytes)}'
                        : photo.path;
                    if (mounted) {
                      setState(() => _photos.add(encoded));
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _resetForm() {
    setState(() {
      _captionController.clear();
      _selectedLocation = null;
      _selectedLatitude = null;
      _selectedLongitude = null;
      _disableComments = false;
      _preventShare = false;
      _photos = [widget.imagePath];
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Formulir direset ke awal'),
        backgroundColor: Color(0xFF165540),
        duration: Duration(seconds: 1),
      ),
    );
  }

  Future<void> _openLocationPicker() async {
    final result = await LocationPickerPage.pick(
      context,
      initialLatitude: _selectedLatitude,
      initialLongitude: _selectedLongitude,
      initialLocationName: _selectedLocation,
    );

    if (result != null && mounted) {
      setState(() {
        _selectedLocation = result['location_name'] as String?;
        _selectedLatitude = (result['latitude'] as num?)?.toDouble();
        _selectedLongitude = (result['longitude'] as num?)?.toDouble();
      });
    }
  }

  Future<void> _submitPost() async {
    final caption = _captionController.text.trim();

    try {
      await PostRepository.addPost(
        imagePath: _photos.isNotEmpty ? _photos.first : widget.imagePath,
        caption: caption,
        location: _selectedLocation,
        latitude: _selectedLatitude,
        longitude: _selectedLongitude,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            caption.isNotEmpty
                ? 'Postingan "$caption" berhasil diunggah!'
                : 'Postingan baru berhasil dibagikan!',
          ),
          backgroundColor: const Color(0xFF165540),
          duration: const Duration(seconds: 2),
        ),
      );

      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengunggah postingan: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final Color fgColor = theme.primaryTextColor;
    final Color softBtnBg = theme.softSurfaceColor;
    final Color dividerCol = theme.dividerColor;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF10140E) : Colors.white,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: theme.pageGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              // 1. Top Bar: Tombol Kembali & Judul "Create Slice"
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20.0,
                  vertical: 12.0,
                ),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: softBtnBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: fgColor,
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      'Create Slice',
                      style: GoogleFonts.poppins(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: fgColor,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Konten Formulir Scrollable
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 10),

                      // Carousel Kartu Foto Postingan yang Dipilih
                      SizedBox(
                        height: 210,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          children: [
                            // Daftar Foto yang Dipilih
                            ..._photos.map((photoPath) => Padding(
                                  padding: const EdgeInsets.only(right: 14.0),
                                  child: Container(
                                    width: 320,
                                    height: 210,
                                    decoration: BoxDecoration(
                                      color: softBtnBg,
                                      borderRadius: BorderRadius.circular(22),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.08),
                                          blurRadius: 12,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(22),
                                      child: _buildSinglePhoto(photoPath),
                                    ),
                                  ),
                                )),

                            // Kartu Tambah Foto Tambahan
                            GestureDetector(
                              onTap: _pickAdditionalPhoto,
                              child: Container(
                                width: 80,
                                height: 210,
                                decoration: BoxDecoration(
                                  color: softBtnBg.withValues(alpha: 0.8),
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(
                                    color: isDark
                                        ? const Color(0xFF536744)
                                        : const Color(0xFFB5D4A2),
                                    width: 1.5,
                                  ),
                                ),
                                child: Center(
                                  child: Icon(
                                    Icons.add_photo_alternate_outlined,
                                    size: 32,
                                    color: fgColor,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Input Caption: "Tambahkan caption..."
                      TextField(
                        controller: _captionController,
                        maxLines: 3,
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          color: fgColor,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Tambahkan caption...',
                          hintStyle: GoogleFonts.poppins(
                            fontSize: 14.5,
                            color: theme.secondaryTextColor
                                .withValues(alpha: 0.85),
                          ),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Tombol Tagar (#) dan Sebutan (@)
                      Row(
                        children: [
                          _buildQuickTagButton(
                            label: '@',
                            onTap: () {
                              _captionController.text += ' @';
                              _captionController.selection =
                                  TextSelection.fromPosition(
                                    TextPosition(
                                      offset: _captionController.text.length,
                                    ),
                                  );
                            },
                          ),
                          const SizedBox(width: 12),
                          _buildQuickTagButton(
                            label: '#',
                            onTap: () {
                              _captionController.text += ' #';
                              _captionController.selection =
                                  TextSelection.fromPosition(
                                    TextPosition(
                                      offset: _captionController.text.length,
                                    ),
                                  );
                            },
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),
                      Divider(color: dividerCol, thickness: 1),
                      const SizedBox(height: 12),

                      // Bagian Pemilihan Lokasi
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            color: fgColor,
                            size: 24,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: GestureDetector(
                              onTap: _openLocationPicker,
                              child: Text(
                                _selectedLocation ?? 'Tambahkan lokasi',
                                style: GoogleFonts.poppins(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                  color: fgColor,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          if (_selectedLocation != null)
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  _selectedLocation = null;
                                  _selectedLatitude = null;
                                  _selectedLongitude = null;
                                });
                              },
                              child: Padding(
                                padding: const EdgeInsets.only(right: 8.0),
                                child: Icon(
                                  Icons.close_rounded,
                                  color: theme.secondaryTextColor,
                                  size: 18,
                                ),
                              ),
                            ),
                          GestureDetector(
                            onTap: _openLocationPicker,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF165540),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.map_outlined,
                                    color: Colors.white,
                                    size: 15,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Pilih Lokasi',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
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
                      const SizedBox(height: 10),

                      // Deretan Chip Negara / Kota
                      SizedBox(
                        height: 38,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          itemCount: _locations.length,
                          separatorBuilder: (context, index) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final loc = _locations[index];
                            final isSelected = _selectedLocation == loc;
                            return GestureDetector(
                              onTap: () {
                                setState(() {
                                  _selectedLocation = isSelected ? null : loc;
                                  _selectedLatitude = null;
                                  _selectedLongitude = null;
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? const Color(0xFF165540)
                                      : softBtnBg,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: Text(
                                    loc,
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: isSelected ? Colors.white : fgColor,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                      const SizedBox(height: 16),
                      Divider(color: dividerCol, thickness: 1),
                      const SizedBox(height: 8),

                      // Toggle 1: Nonaktifkan komentar
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.speaker_notes_off_outlined,
                                color: fgColor,
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Nonaktifkan komentar',
                                style: GoogleFonts.poppins(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w500,
                                  color: fgColor,
                                ),
                              ),
                            ],
                          ),
                          Switch.adaptive(
                            value: _disableComments,
                            activeThumbColor: const Color(0xFF165540),
                            activeTrackColor: const Color(0xFFB5D4A2),
                            onChanged: (val) {
                              setState(() => _disableComments = val);
                            },
                          ),
                        ],
                      ),

                      // Toggle 2: Jangan bagikan postingan
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Transform.rotate(
                                angle: -0.4,
                                child: Icon(
                                  Icons.send_outlined,
                                  color: fgColor,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Jangan bagikan postingan',
                                style: GoogleFonts.poppins(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w500,
                                  color: fgColor,
                                ),
                              ),
                            ],
                          ),
                          Switch.adaptive(
                            value: _preventShare,
                            activeThumbColor: const Color(0xFF165540),
                            activeTrackColor: const Color(0xFFB5D4A2),
                            onChanged: (val) {
                              setState(() => _preventShare = val);
                            },
                          ),
                        ],
                      ),

                      const SizedBox(height: 28),

                      // 3. Dua Tombol Aksi: "Mulai Awal" dan "Posting"
                      Row(
                        children: [
                          // Tombol "Mulai Awal"
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: ElevatedButton(
                                onPressed: _resetForm,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: softBtnBg,
                                  foregroundColor: fgColor,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: Text(
                                  'Mulai Awal',
                                  style: GoogleFonts.poppins(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),

                          // Tombol "Posting" (Gradasi Hijau Segar)
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF729B5E),
                                      Color(0xFF1E5B47),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF165540)
                                          .withValues(alpha: 0.25),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: ElevatedButton(
                                  onPressed: _submitPost,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  child: Text(
                                    'Posting',
                                    style: GoogleFonts.poppins(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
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

  /// Tombol Cepat Tagar / Sebutan (@ dan #)
  Widget _buildQuickTagButton({
    required String label,
    required VoidCallback onTap,
  }) {
    final theme = ThemeController.instance;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 38,
        decoration: BoxDecoration(
          color: theme.softSurfaceColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: theme.primaryTextColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSinglePhoto(String path) {
    if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => const Center(
          child: Icon(
            Icons.image_outlined,
            size: 64,
            color: Color(0xFF165540),
          ),
        ),
      );
    } else {
      return Image.file(
        File(path),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => const Center(
          child: Icon(
            Icons.image_outlined,
            size: 64,
            color: Color(0xFF165540),
          ),
        ),
      );
    }
  }
}
