import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../firebase/notification_service.dart';
import '../mode_gelap_terang/theme_controller.dart';
import '../services/api_service.dart';
import '../theme/qcumber_colors.dart';
import '../widgets/popups/report_processed_dialog.dart';

/// Halaman Laporkan Masalah Qcumber
/// Konversi presisi 99% dari Figma `figma/laporan masalah/Laporkan Masalah.png` (402 x 1075)
///
/// Fitur:
/// 1. Top bar: Tombol back '<' + Judul "Laporkan Masalah" dengan latar gradasi hijau khas Qcumber
/// 2. Seksi "Pilih Kategori":
///    - Opsi Macet, Gagal Upload, Chat & Notif, Akun/Login dengan custom radio button #165540
///    - Opsi "Lainnya" dengan input textfield rounded border #165540 dan latar #E9F1E4
/// 3. Seksi "Detail Kendala":
///    - Kotak textarea multiline dengan latar #E9F1E4 dan border #165540
///    - Hint text: "Ceritakan kendala apa yang kamu alami"
/// 4. Kartu "Sertakan Log Sistem":
///    - Latar #E9F1E4, border halus & bayangan lembut
///    - Deskripsi: "Kirim info teknis perangkat otomatis agar tim lebih cepat melacak bug"
///    - Toggle switch interaktif (aktif secara default sesuai Figma)
/// 5. Tombol Stadium "Kirim Laporan":
///    - Warna #165540 dengan teks putih tebal
///    - Menampilkan dialog pop-up konfirmasi `ReportProcessedDialog`
class LaporkanMasalahPage extends StatefulWidget {
  const LaporkanMasalahPage({super.key});

  @override
  State<LaporkanMasalahPage> createState() => _LaporkanMasalahPageState();
}

class _LaporkanMasalahPageState extends State<LaporkanMasalahPage> {
  // Kategori yang dipilih (default 'Lainnya' sesuai Figma Laporkan Masalah-1.png)
  String? _selectedCategory = 'Lainnya';

  // Controller untuk input teks Lainnya dan Detail Kendala
  final TextEditingController _lainnyaController =
      TextEditingController(text: 'Bug');
  final TextEditingController _detailController = TextEditingController();

  // Switch Sertakan Log Sistem (default true sesuai Figma)
  bool _includeSystemLogs = true;

  // Daftar opsi kategori utama
  static const List<String> _categories = [
    'Macet',
    'Gagal Upload',
    'Chat & Notif',
    'Akun/Login',
  ];

  @override
  void dispose() {
    _lainnyaController.dispose();
    _detailController.dispose();
    super.dispose();
  }

  void _submitReport() {
    final category = _selectedCategory == 'Lainnya'
        ? (_lainnyaController.text.trim().isNotEmpty
            ? _lainnyaController.text.trim()
            : 'Lainnya')
        : (_selectedCategory ?? 'Lainnya');
    final detail = _detailController.text.trim().isNotEmpty
        ? _detailController.text.trim()
        : 'Laporan masalah dari aplikasi (Log sistem: $_includeSystemLogs)';

    ApiService.submitReport(
      category: category,
      description: detail,
    );

    NotificationService.instance.recordActivity(
      title: 'Laporan Masalah Terkirim',
      body: '[$category] $detail',
      type: 'report',
    );

    // Tampilkan dialog laporan diproses sesuai Figma Laporan diproses.png
    showReportProcessedDialog(
      context,
      onDone: () {
        if (mounted) {
          Navigator.of(context).maybePop();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final Color fgColor = theme.primaryTextColor;
    final Color subColor = theme.secondaryTextColor;
    final Color inputBg = isDark ? const Color(0xFF181E15) : const Color(0xFFE9F1E4);
    final Color borderCol = isDark ? const Color(0xFF82A86C) : QcumberColors.primaryGreen;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F140D) : Colors.white,
      body: Container(
        decoration: BoxDecoration(
          gradient: theme.settingsGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              // 1. Header Top Bar
              _buildTopBar(fgColor),

              // 2. Isi Formulir Laporan Masalah (Scrollable)
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 18.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 18),

                      // ==========================================
                      // SEKSI 1: PILIH KATEGORI
                      // ==========================================
                      Text(
                        'Pilih Kategori',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: fgColor,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Daftar 4 Kategori Utama dengan Radio Button
                      for (final category in _categories) ...[
                        _buildCategoryRadioItem(category, fgColor),
                        Divider(
                          height: 22,
                          thickness: 1,
                          color: theme.dividerColor,
                        ),
                      ],

                      // Opsi "Lainnya"
                      const SizedBox(height: 2),
                      InkWell(
                        onTap: () {
                          setState(() {
                            _selectedCategory = 'Lainnya';
                          });
                        },
                        child: Text(
                          'Lainnya',
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: fgColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Input Box untuk Kategori Lainnya
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: 256,
                          height: 40,
                          decoration: BoxDecoration(
                            color: inputBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: borderCol,
                              width: 1.2,
                            ),
                          ),
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: TextField(
                            controller: _lainnyaController,
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: fgColor,
                              fontWeight: FontWeight.w500,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Tulis kendala yang kamu alami..',
                              hintStyle: GoogleFonts.poppins(
                                fontSize: 12,
                                color: subColor.withValues(alpha: 0.75),
                                fontWeight: FontWeight.w400,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                            onTap: () {
                              setState(() {
                                _selectedCategory = 'Lainnya';
                              });
                            },
                            onChanged: (value) {
                              if (_selectedCategory != 'Lainnya') {
                                setState(() {
                                  _selectedCategory = 'Lainnya';
                                });
                              }
                            },
                          ),
                        ),
                      ),

                      const SizedBox(height: 26),

                      // ==========================================
                      // SEKSI 2: DETAIL KENDALA
                      // ==========================================
                      Text(
                        'Detail Kendala',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: fgColor,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Kotak Text Area Detail Kendala
                      Container(
                        width: double.infinity,
                        height: 130,
                        decoration: BoxDecoration(
                          color: inputBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: borderCol,
                            width: 1.2,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: TextField(
                          controller: _detailController,
                          maxLines: null,
                          expands: true,
                          textAlignVertical: TextAlignVertical.top,
                          style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            color: fgColor,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Ceritakan kendala apa yang kamu alami',
                            hintStyle: GoogleFonts.poppins(
                              fontSize: 13,
                              color: subColor.withValues(alpha: 0.75),
                              fontWeight: FontWeight.w400,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // ==========================================
                      // SEKSI 3: SERTAKAN LOG SISTEM CARD
                      // ==========================================
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: inputBg,
                          borderRadius: BorderRadius.circular(14),
                          border: isDark
                              ? Border.all(color: const Color(0xFF3D5234))
                              : null,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.08),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Sertakan Log Sistem',
                                    style: GoogleFonts.poppins(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: fgColor,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Kirim info teknis perangkat otomatis agar tim lebih cepat melacak bug',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w400,
                                      color: subColor,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),

                            // Custom Pill Switch
                            _buildCustomSwitch(
                              value: _includeSystemLogs,
                              activeColor: isDark
                                  ? const Color(0xFF82A86C)
                                  : QcumberColors.primaryGreen,
                              onChanged: (val) {
                                setState(() {
                                  _includeSystemLogs = val;
                                });
                              },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 36),

                      // ==========================================
                      // SEKSI 4: TOMBOL KIRIM LAPORAN
                      // ==========================================
                      Center(
                        child: SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12.0),
                            child: ElevatedButton(
                              onPressed: _submitReport,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isDark
                                    ? const Color(0xFF2B6F56)
                                    : QcumberColors.primaryGreen,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: const StadiumBorder(),
                              ),
                              child: Text(
                                'Kirim Laporan',
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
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

  /// Top Bar Header dengan Tombol Kembali dan Judul Halaman
  Widget _buildTopBar(Color fgColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: fgColor,
              size: 22,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          const SizedBox(width: 14),
          Text(
            'Laporkan Masalah',
            style: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }

  /// Item Radio Kategori dengan Lingkaran Custom
  Widget _buildCategoryRadioItem(String category, Color fgColor) {
    final bool isSelected = _selectedCategory == category;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedCategory = category;
        });
      },
      splashColor: QcumberColors.cucumberGreen.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4.0),
        child: Row(
          children: [
            Text(
              category,
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: fgColor,
              ),
            ),
            const Spacer(),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: fgColor,
                  width: 2.2,
                ),
              ),
              child: isSelected
                  ? Center(
                      child: Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: fgColor,
                        ),
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  /// Custom Pill Switch Toggle
  Widget _buildCustomSwitch({
    required bool value,
    required Color activeColor,
    required ValueChanged<bool> onChanged,
  }) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        width: 44,
        height: 24,
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: value ? activeColor : const Color(0xFF536744),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 19,
            height: 19,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 2,
                  offset: Offset(0, 1),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

