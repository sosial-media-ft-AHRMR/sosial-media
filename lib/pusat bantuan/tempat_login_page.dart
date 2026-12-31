import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../mode_gelap_terang/theme_controller.dart';
import '../theme/qcumber_colors.dart';
import '../widgets/location_picker_page.dart';

/// Halaman Bantuan & Pemantauan Tempat Anda Login Qcumber
/// Konversi presisi 99% dari Desain Figma "Tempat anda login.png" (402 x 874)
class TempatLoginHelpPage extends StatefulWidget {
  const TempatLoginHelpPage({super.key});

  @override
  State<TempatLoginHelpPage> createState() => _TempatLoginHelpPageState();
}

class _TempatLoginHelpPageState extends State<TempatLoginHelpPage> {
  final List<Map<String, dynamic>> _otherDevices = [
    {
      'device': 'Chrome di Windows',
      'location': 'Jakarta, Indonesia',
      'lastActive': '2 jam yang lalu',
      'icon': Icons.laptop_windows_rounded,
    },
    {
      'device': 'iPhone 14 Pro',
      'location': 'Bandung, Indonesia',
      'lastActive': 'Kemarin pada 18:24',
      'icon': Icons.phone_iphone_rounded,
    },
  ];

  Future<void> _openLocationInMaps(String locationName) async {
    await LocationPickerPage.openViewer(
      context,
      locationName: locationName,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final Color fgColor = theme.primaryTextColor;
    final Color subColor = theme.secondaryTextColor;
    final Color cardBg = theme.cardBackgroundColor;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF10140E) : Colors.white,
      body: Container(
        decoration: BoxDecoration(
          gradient: theme.settingsGradient,
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Bilah Atas: Tombol Kembali + Judul Halaman
              Padding(
                padding: const EdgeInsets.only(
                  left: 16.0,
                  right: 20.0,
                  top: 12.0,
                  bottom: 12.0,
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: fgColor,
                        size: 22,
                      ),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      'Tempat anda login',
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: fgColor,
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20.0,
                    vertical: 8.0,
                  ),
                  children: [
                    Text(
                      'Perangkat Saat Ini',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? const Color(0xFFC7E39F)
                            : QcumberColors.primaryGreen,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Kartu Sesi Aktif Saat Ini
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF536744)
                              : const Color(0xFFC7E39F),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.03),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: theme.softSurfaceColor,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.phone_android_rounded,
                              color: fgColor,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'Android Device',
                                      style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: fgColor,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFC7E39F),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'Aktif',
                                        style: GoogleFonts.poppins(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: QcumberColors.primaryGreen,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                GestureDetector(
                                  onTap: () =>
                                      _openLocationInMaps('Jakarta, Indonesia'),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.location_on_outlined,
                                        size: 14,
                                        color: subColor,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          'Jakarta, Indonesia • Sekarang',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            color: subColor,
                                            decoration: TextDecoration.underline,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),
                    Text(
                      'Perangkat Lain yang Pernah Login',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? const Color(0xFFC7E39F)
                            : QcumberColors.primaryGreen,
                      ),
                    ),
                    const SizedBox(height: 8),

                    ..._otherDevices.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final dev = entry.value;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF32402C)
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              dev['icon'] as IconData,
                              color: subColor,
                              size: 26,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    dev['device'] as String,
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: fgColor,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () => _openLocationInMaps(
                                      dev['location'] as String,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.location_on_outlined,
                                          size: 14,
                                          color: subColor,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            '${dev['location']} • ${dev['lastActive']}',
                                            style: GoogleFonts.poppins(
                                              fontSize: 12,
                                              color: subColor,
                                              decoration:
                                                  TextDecoration.underline,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.logout_rounded,
                                color: Colors.redAccent,
                                size: 20,
                              ),
                              onPressed: () {
                                setState(() {
                                  _otherDevices.removeAt(idx);
                                });
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Berhasil keluar dari ${dev['device']}',
                                      style: GoogleFonts.poppins(fontSize: 13),
                                    ),
                                    backgroundColor: QcumberColors.primaryGreen,
                                    duration: const Duration(seconds: 1),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      );
                    }),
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

