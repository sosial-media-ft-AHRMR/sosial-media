import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../mode_gelap_terang/theme_controller.dart';

/// Pop-up / Bottom Sheet "Dokumen/gambar"
/// Sesuai 100% dengan Desain Figma Media Sosial Qcumber
/// Mengembalikan pilihan:
/// - 'pdf'  : Pengguna memilih Tambahkan File PDF
/// - 'foto' : Pengguna memilih Tambahkan Foto (lanjut ke Pratinjau Gambar)
class DokumenGambarSheet extends StatelessWidget {
  const DokumenGambarSheet({super.key});

  /// Helper untuk memunculkan pop up Dokumen/gambar dari bawah layar
  static Future<String?> show(BuildContext context) {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (context) => const DokumenGambarSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeController.instance.isDarkMode;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Label Header "Dokumen/gambar" Khas Figma
        Padding(
          padding: const EdgeInsets.only(left: 22, bottom: 8),
          child: Text(
            'Dokumen/gambar',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: isDark ? const Color(0xFFC7E39F) : const Color(0xFF6B8074),
            ),
          ),
        ),

        // Kontainer Utama Pop-up Bergradasi Sage Green Khas Figma
        Container(
          width: double.infinity,
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 26,
            bottom: MediaQuery.of(context).padding.bottom > 0
                ? MediaQuery.of(context).padding.bottom + 16
                : 28,
          ),
          decoration: BoxDecoration(
            gradient: isDark
                ? const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Color(0xFF1A2217),
                      Color(0xFF33472B),
                    ],
                  )
                : const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Color(0xFFF9FCF8), // Putih kehijauan sangat lembut di kiri
                      Color(0xFFB8D7B0), // Hijau sage pastel di kanan
                    ],
                  ),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: [
              BoxShadow(
                color: Color(0x2A000000),
                blurRadius: 24,
                offset: Offset(0, -6),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // 1. Tombol Tambahkan File PDF
              Expanded(
                child: _buildActionItem(
                  label: 'Tambahkan File PDF',
                  iconWidget: _buildPdfIcon(),
                  onTap: () {
                    Navigator.of(context).pop('pdf');
                  },
                ),
              ),

              // 2. Tombol Tambahkan Foto (Lanjut ke Pratinjau Gambar)
              Expanded(
                child: _buildActionItem(
                  label: 'Tambahkan Foto',
                  iconWidget: _buildFotoIcon(),
                  onTap: () {
                    Navigator.of(context).pop('foto');
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActionItem({
    required String label,
    required Widget iconWidget,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            iconWidget,
            const SizedBox(height: 12),
            Text(
              label,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: ThemeController.instance.primaryTextColor,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Icon Dokumen PDF Presisi Sesuai Figma
  Widget _buildPdfIcon() {
    return Container(
      width: 48,
      height: 56,
      decoration: const BoxDecoration(
        color: Color(0xFF165540),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(8),
          bottomLeft: Radius.circular(8),
          bottomRight: Radius.circular(8),
          topRight: Radius.circular(18), // Sudut lipatan kertas atas kanan
        ),
      ),
      child: Stack(
        children: [
          // Sudut Lipatan Kertas
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              width: 15,
              height: 15,
              decoration: const BoxDecoration(
                color: Color(0xFFE8F2E6),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(6),
                ),
              ),
            ),
          ),
          // Tulisan "PDF"
          const Center(
            child: Text(
              'PDF',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 13,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Icon Galeri Foto Dua Frame Presisi Sesuai Figma
  Widget _buildFotoIcon() {
    return SizedBox(
      width: 56,
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Frame belakang (Border L)
          Positioned(
            left: 3,
            bottom: 3,
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                border: Border.all(
                  color: const Color(0xFF165540),
                  width: 3.2,
                ),
                borderRadius: BorderRadius.circular(9),
              ),
            ),
          ),
          // Frame depan dengan bukit/gunung
          Positioned(
            right: 3,
            top: 3,
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFFF9FCF8),
                border: Border.all(
                  color: const Color(0xFF165540),
                  width: 3.2,
                ),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Stack(
                children: [
                  // Simbol matahari kecil di kanan atas
                  Positioned(
                    top: 5,
                    right: 6,
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFF165540),
                      ),
                    ),
                  ),
                  // Simbol bukit/gunung di bawah (diposisikan agar bebas overflow)
                  Positioned(
                    bottom: 2,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          ClipPath(
                            clipper: _TriangleClipper(),
                            child: Container(
                              width: 13,
                              height: 14,
                              color: const Color(0xFF165540),
                            ),
                          ),
                          const SizedBox(width: 1.5),
                          ClipPath(
                            clipper: _TriangleClipper(),
                            child: Container(
                              width: 9,
                              height: 9,
                              color: const Color(0xFF165540),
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
        ],
      ),
    );
  }
}

class _TriangleClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.moveTo(size.width / 2, 0);
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
