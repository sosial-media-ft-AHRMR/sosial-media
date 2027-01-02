import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sosial_media/theme/qcumber_colors.dart';
import 'package:sosial_media/widgets/user_avatar_image.dart';

/// Halaman Kirim Gambar (Preview & Kirim Foto Asli dari Galeri Perangkat)
class KirimGambarScreen extends StatefulWidget {
  final String contactName;
  final String avatarAsset;
  final String? initialImage;
  final String? initialCaption;

  const KirimGambarScreen({
    super.key,
    this.contactName = 'Teman',
    this.avatarAsset = '',
    this.initialImage,
    this.initialCaption,
  });

  @override
  State<KirimGambarScreen> createState() => _KirimGambarScreenState();
}

class _KirimGambarScreenState extends State<KirimGambarScreen> {
  static const MethodChannel _mediaChannel =
      MethodChannel('qcumber/media_permissions');

  final TextEditingController _captionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  final List<String> _galleryImages = [];
  String? _selectedImage;
  bool _isLoading = true;
  bool _permissionGranted = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialImage != null && widget.initialImage!.isNotEmpty) {
      _selectedImage = widget.initialImage;
    }
    if (widget.initialCaption != null && widget.initialCaption!.isNotEmpty) {
      _captionController.text = widget.initialCaption!;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDeviceGallery();
    });
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<bool> _ensureGalleryPermission() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      // MainActivity.hasGalleryAccess() langsung mengembalikan true jika izin sudah diberikan sebelumnya
      final alreadyGranted =
          await _mediaChannel.invokeMethod<bool>('hasGalleryPermission');
      if (alreadyGranted == true) return true;

      final requested =
          await _mediaChannel.invokeMethod<bool>('requestGalleryPermission');
      return requested == true;
    } catch (_) {
      return true;
    }
  }

  Future<void> _loadDeviceGallery() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    final granted = await _ensureGalleryPermission();
    if (!mounted) return;

    if (!granted) {
      setState(() {
        _permissionGranted = false;
        _isLoading = false;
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
      _permissionGranted = true;
      _galleryImages
        ..clear()
        ..addAll(loaded);
      if (_selectedImage == null && _galleryImages.isNotEmpty) {
        _selectedImage = _galleryImages.first;
      }
      _isLoading = false;
    });
  }

  Future<void> _pickFromSystemGallery() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1440,
        maxHeight: 1440,
        imageQuality: 85,
      );
      if (picked != null && mounted) {
        setState(() {
          if (!_galleryImages.contains(picked.path)) {
            _galleryImages.insert(0, picked.path);
          }
          _selectedImage = picked.path;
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

  void _kirimGambar() {
    final selected = _selectedImage;
    if (selected == null || selected.isEmpty) return;
    Navigator.of(context).pop({
      'image': selected,
      'caption': _captionController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(
              child: _buildMainPreview(),
            ),
            if (_galleryImages.isNotEmpty) _buildThumbnailStrip(),
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildMainPreview() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: QcumberColors.limeGreen),
      );
    }

    if (!_permissionGranted) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.photo_library_outlined,
                color: Colors.white54,
                size: 56,
              ),
              const SizedBox(height: 12),
              const Text(
                'Izin akses galeri diperlukan untuk menampilkan foto perangkat.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadDeviceGallery,
                style: ElevatedButton.styleFrom(
                  backgroundColor: QcumberColors.primaryGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: const Text('Izinkan Akses Galeri'),
              ),
            ],
          ),
        ),
      );
    }

    final selected = _selectedImage;
    if (selected == null || selected.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.image_outlined,
                color: Colors.white54,
                size: 56,
              ),
              const SizedBox(height: 12),
              const Text(
                'Belum ada foto yang ditemukan di galeri.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _pickFromSystemGallery,
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Pilih Foto dari Galeri'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: QcumberColors.primaryGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: _buildImageWidget(selected, fit: BoxFit.contain),
        ),
      ),
    );
  }

  Widget _buildImageWidget(String path, {required BoxFit fit}) {
    final fallback = Container(
      height: 240,
      width: double.infinity,
      color: const Color(0xFF1E2621),
      alignment: Alignment.center,
      child: const Icon(
        Icons.broken_image_rounded,
        color: QcumberColors.cucumberGreen,
        size: 56,
      ),
    );

    if (path.startsWith('assets/')) {
      return Image.asset(path, fit: fit, errorBuilder: (_, _, _) => fallback);
    }
    return Image.file(
      File(path),
      fit: fit,
      errorBuilder: (_, _, _) => fallback,
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 4),
          UserAvatarImage(
            imageUrl: widget.avatarAsset,
            size: 34,
            backgroundColor: QcumberColors.primaryGreen,
            iconColor: Colors.white,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Kirim ke',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                Text(
                  widget.contactName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Pilih dari Galeri Sistem',
            icon: const Icon(Icons.photo_library_outlined, color: Colors.white),
            onPressed: _pickFromSystemGallery,
          ),
        ],
      ),
    );
  }

  Widget _buildThumbnailStrip() {
    return Container(
      height: 72,
      margin: const EdgeInsets.only(bottom: 12),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: _galleryImages.length,
        itemBuilder: (context, index) {
          final img = _galleryImages[index];
          final isSelected = img == _selectedImage;

          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedImage = img;
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
              width: 58,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? QcumberColors.limeGreen : Colors.white24,
                  width: isSelected ? 3.0 : 1.0,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: _buildImageWidget(img, fit: BoxFit.cover),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBottomBar() {
    final canSend = _selectedImage != null && _selectedImage!.isNotEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
      decoration: const BoxDecoration(
        color: Color(0xFF141916),
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF222B25),
                borderRadius: BorderRadius.circular(26),
              ),
              child: TextField(
                controller: _captionController,
                style: const TextStyle(color: Colors.white, fontSize: 15),
                decoration: const InputDecoration(
                  hintText: 'Tambahkan keterangan..',
                  hintStyle: TextStyle(color: Colors.white54, fontSize: 14),
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: canSend ? _kirimGambar : null,
            child: Opacity(
              opacity: canSend ? 1.0 : 0.45,
              child: Container(
                width: 50,
                height: 50,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      Color(0xFF82A86C),
                      Color(0xFF165540),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: const Icon(
                  Icons.send_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
