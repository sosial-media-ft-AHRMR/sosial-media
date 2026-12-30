import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../mode_gelap_terang/theme_controller.dart';
import '../../theme/qcumber_colors.dart';

/// Share Bottom Sheet Qcumber
/// Konversi presisi dari Desain Figma "Share.png" + header judul, pratinjau tautan, & Mode Gelap
class ShareBottomSheet extends StatelessWidget {
  final String? title;
  final String? postUrl;
  final String? postAuthor;
  final String? postLocation;
  final double? latitude;
  final double? longitude;
  final bool isProfile;
  final VoidCallback? onAddToStory;
  final VoidCallback? onCopyLink;
  final VoidCallback? onShareExternal;

  const ShareBottomSheet({
    super.key,
    this.title,
    this.postUrl,
    this.postAuthor,
    this.postLocation,
    this.latitude,
    this.longitude,
    this.isProfile = false,
    this.onAddToStory,
    this.onCopyLink,
    this.onShareExternal,
  });

  String get _resolvedShareUrl {
    if (postUrl != null && postUrl!.trim().isNotEmpty) {
      return postUrl!.trim();
    }
    if (latitude != null && longitude != null) {
      return 'https://www.openstreetmap.org/?mlat=$latitude&mlon=$longitude#map=16/$latitude/$longitude';
    }
    return 'https://qcumber.app/post/share-preview';
  }

  String get _shareMessage {
    final shareLink = _resolvedShareUrl;
    final authorPrefix =
        postAuthor != null && postAuthor!.isNotEmpty ? ' oleh $postAuthor' : '';
    final locationSuffix = postLocation != null && postLocation!.trim().isNotEmpty
        ? ' (${postLocation!.trim()})'
        : '';
    return 'Lihat postingan$authorPrefix$locationSuffix di Qcumber: $shareLink';
  }

  Future<void> _shareViaSystem() async {
    await Share.share(
      _shareMessage,
      subject: 'Bagikan Postingan Qcumber',
    );
  }

  Future<void> _openWhatsApp(BuildContext context) async {
    final waUri = Uri.https('wa.me', '/', {'text': _shareMessage});
    final launched = await launchUrl(
      waUri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tidak dapat membuka WhatsApp',
            style: GoogleFonts.poppins(fontSize: 13),
          ),
          backgroundColor: QcumberColors.primaryGreen,
        ),
      );
    }
  }

  Future<void> _openExternalBrowser(BuildContext context) async {
    final targetUrl = postUrl ?? 'https://qcumber.app/post/share-preview';
    final uri = Uri.parse(targetUrl);
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tidak dapat membuka browser eksternal',
            style: GoogleFonts.poppins(fontSize: 13),
          ),
          backgroundColor: QcumberColors.primaryGreen,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeController.instance.isDarkMode;
    final bgColor = isDark ? const Color(0xFF25281E) : const Color(0xFFE9F1E4);
    final primaryText = isDark ? Colors.white : QcumberColors.primaryGreen;
    final subText = isDark ? Colors.white70 : QcumberColors.sageText;
    final dividerColor =
        isDark ? Colors.white.withValues(alpha: 0.14) : const Color(0xFFD0DFC9);
    final chipBg = isDark ? const Color(0xFF2D3326) : Colors.white;
    final chipBorder = isDark
        ? QcumberColors.lightSage.withValues(alpha: 0.35)
        : const Color(0xFFD0DFC9);
    final effectiveUrl = _resolvedShareUrl;
    final effectiveTitle = title ??
        (postAuthor != null && postAuthor!.isNotEmpty
            ? (isProfile
                ? 'Bagikan profil $postAuthor'
                : 'Bagikan postingan @$postAuthor')
            : (isProfile ? 'Bagikan Profil' : 'Bagikan Postingan'));

    // Daftar kontak untuk kirim langsung sesuai desain Figma
    final contacts = [
      {'name': 'Rangga', 'avatar': 'assets/feed/story_rangga.png'},
      {'name': 'Your.Idol', 'avatar': 'assets/feed/avatar_your_idol.png'},
      {'name': 'Shawn', 'avatar': 'assets/feed/avatar_shawn.png'},
      {'name': 'MrShadow', 'avatar': 'assets/feed/avatar_mrshadow.png'},
      {'name': 'Peter', 'avatar': 'assets/feed/avatar_peter.png'},
    ];

    void copyLinkAction() {
      Navigator.pop(context);
      Clipboard.setData(ClipboardData(text: effectiveUrl));
      if (onCopyLink != null) {
        onCopyLink!();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Tautan berhasil disalin ke papan klip',
              style: GoogleFonts.poppins(fontSize: 13, color: Colors.white),
            ),
            duration: const Duration(seconds: 1),
            backgroundColor: QcumberColors.primaryGreen,
          ),
        );
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 14.0),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle Bar
            Center(
              child: Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: (isDark ? QcumberColors.lightSage : const Color(0xFF82A86C))
                      .withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Header Judul Ringkas
            Text(
              effectiveTitle,
              style: GoogleFonts.poppins(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: primaryText,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 10),

            // Pratinjau Tautan + Tombol Salin Cepat
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: chipBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: chipBorder),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.link_rounded,
                    size: 18,
                    color: isDark
                        ? QcumberColors.limeGreen
                        : QcumberColors.primaryGreen,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      effectiveUrl,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: subText,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: copyLinkAction,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: QcumberColors.primaryGreen,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Salin',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 1. Deretan Avatar Kontak (Kirim Langsung)
            SizedBox(
              height: 76,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: contacts.length,
                separatorBuilder: (context, index) => const SizedBox(width: 14),
                itemBuilder: (context, index) {
                  final contact = contacts[index];
                  return GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isProfile
                                ? 'Profil terkirim ke ${contact['name']}'
                                : 'Postingan terkirim ke ${contact['name']}',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: Colors.white,
                            ),
                          ),
                          duration: const Duration(seconds: 1),
                          backgroundColor: QcumberColors.primaryGreen,
                        ),
                      );
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: (isDark
                                      ? QcumberColors.limeGreen
                                      : QcumberColors.cucumberGreen)
                                  .withValues(alpha: 0.6),
                              width: 1.5,
                            ),
                          ),
                          child: ClipOval(
                            child: Image.asset(
                              contact['avatar']!,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  Icon(
                                Icons.person,
                                color: primaryText,
                                size: 28,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        SizedBox(
                          width: 58,
                          child: Text(
                            contact['name']!,
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: primaryText,
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 14),
            Divider(color: dividerColor, height: 1),
            const SizedBox(height: 14),

            // 2. Tombol Aksi Bawah
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                if (!isProfile)
                  _buildActionButton(
                    isDark: isDark,
                    icon: Icons.add_circle_outline_rounded,
                    label: 'Tambahkan ke\ncerita',
                    onTap: () {
                      Navigator.pop(context);
                      if (onAddToStory != null) {
                        onAddToStory!();
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Membagikan ke Cerita Anda',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: Colors.white,
                              ),
                            ),
                            duration: const Duration(seconds: 1),
                            backgroundColor: QcumberColors.primaryGreen,
                          ),
                        );
                      }
                    },
                  ),
                _buildActionButton(
                  isDark: isDark,
                  icon: Icons.link_rounded,
                  label: 'Salin Tautan',
                  onTap: copyLinkAction,
                ),
                _buildActionButton(
                  isDark: isDark,
                  icon: Icons.share_outlined,
                  label: 'Bagikan',
                  onTap: () async {
                    Navigator.pop(context);
                    if (onShareExternal != null) {
                      onShareExternal!();
                    } else {
                      await _shareViaSystem();
                    }
                  },
                ),
                _buildActionButton(
                  isDark: isDark,
                  icon: Icons.chat_outlined,
                  label: 'WhatsApp',
                  onTap: () async {
                    Navigator.pop(context);
                    await _openWhatsApp(context);
                  },
                ),
                _buildActionButton(
                  isDark: isDark,
                  icon: Icons.open_in_browser_rounded,
                  label: 'Browser',
                  onTap: () async {
                    Navigator.pop(context);
                    await _openExternalBrowser(context);
                  },
                ),
              ],
            ),

            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required bool isDark,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final textColor = isDark ? Colors.white : QcumberColors.primaryGreen;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF2D3326) : Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              icon,
              size: 22,
              color: isDark ? QcumberColors.limeGreen : QcumberColors.primaryGreen,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              color: textColor,
              height: 1.2,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Helper function untuk memanggil ShareBottomSheet
Future<void> showShareBottomSheet(
  BuildContext context, {
  String? title,
  String? postUrl,
  String? postAuthor,
  String? postLocation,
  double? latitude,
  double? longitude,
  bool isProfile = false,
  VoidCallback? onAddToStory,
  VoidCallback? onCopyLink,
  VoidCallback? onShareExternal,
}) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (context) => ShareBottomSheet(
      title: title,
      postUrl: postUrl,
      postAuthor: postAuthor,
      postLocation: postLocation,
      latitude: latitude,
      longitude: longitude,
      isProfile: isProfile,
      onAddToStory: onAddToStory,
      onCopyLink: onCopyLink,
      onShareExternal: onShareExternal,
    ),
  );
}

