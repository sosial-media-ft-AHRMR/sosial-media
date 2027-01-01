import 'package:flutter/material.dart';
import 'package:sosial_media/theme/qcumber_colors.dart';
import 'package:sosial_media/widgets/user_avatar_image.dart';

/// Halaman Kirim Gambar (Preview & Kirim Foto ke Percakapan)
/// Mengikuti gaya desain media sosial Qcumber dengan palet warna resmi Figma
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
  final TextEditingController _captionController = TextEditingController();

  // Koleksi gambar galeri siap kirim dari aset lokal
  final List<String> _availableImages = [
    "assets/images/Men's photo selfie.jpg",
    'assets/images/Shawn (Post).jpg',
    'assets/feed/cake_swan.png',
    'assets/images/thv (post).jpg',
    'assets/images/Peter (Post).jpg',
    'assets/images/Burning.jpg',
    'assets/images/Alexumber (post 1).jpg',
    'assets/images/Your.Idol (Post).jpg',
  ];

  late String _selectedImage;

  @override
  void initState() {
    super.initState();
    _selectedImage = widget.initialImage ?? _availableImages.first;
    if (widget.initialCaption != null && widget.initialCaption!.isNotEmpty) {
      _captionController.text = widget.initialCaption!;
    }
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  void _kirimGambar() {
    Navigator.of(context).pop({
      'image': _selectedImage,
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
            // 1. Top Bar / Header Navigasi
            _buildTopBar(),

            // 2. Tampilan Gambar Utama (Preview Besar)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.asset(
                      _selectedImage,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => Container(
                        height: 260,
                        width: double.infinity,
                        color: const Color(0xFF1E2621),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.broken_image_rounded,
                          color: QcumberColors.cucumberGreen,
                          size: 64,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // 3. Pilihan Thumbnail Foto dari Galeri
            _buildThumbnailStrip(),

            // 4. Input Keterangan Pesan & Tombol Kirim
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  /// App Bar Atas: Tombol Kembali, Info Penerima, & Tool Aksi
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
            icon: const Icon(Icons.crop_rotate_rounded, color: Colors.white),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Fitur potong/putar gambar aktif'),
                  duration: Duration(milliseconds: 900),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.text_fields_rounded, color: Colors.white),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Tambahkan teks pada gambar'),
                  duration: Duration(milliseconds: 900),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Thumbnail Horizontal Galeri
  Widget _buildThumbnailStrip() {
    return Container(
      height: 72,
      margin: const EdgeInsets.only(bottom: 12),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: _availableImages.length,
        itemBuilder: (context, index) {
          final img = _availableImages[index];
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
                child: Image.asset(
                  img,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Bagian Bawah: Field Tambah Keterangan & Tombol Kirim Hijau Qcumber
  Widget _buildBottomBar() {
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
            onTap: _kirimGambar,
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
        ],
      ),
    );
  }
}

