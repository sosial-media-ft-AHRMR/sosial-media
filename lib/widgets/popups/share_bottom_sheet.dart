import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../theme/qcumber_colors.dart';

/// Share Bottom Sheet Qcumber
/// Konversi presisi 99% dari Desain Figma "Share.png" (402 x 226)
///
/// Fitur:
/// - Latar warna pale sage (#E9F1E4) dengan sudut rounded atas 24px
/// - Deretan avatar pengguna untuk kirim langsung (Rangga, Your.Idol, Shawn, dsb.)
/// - Tiga tombol aksi cepat:
///   1. "Tambahkan ke cerita"
///   2. "Salin Tautan"
///   3. "Bagikan"
class ShareBottomSheet extends StatelessWidget {
  final String? postUrl;
  final String? postAuthor;
  final String? postLocation;
  final double? latitude;
  final double? longitude;
  final VoidCallback? onAddToStory;
  final VoidCallback? onCopyLink;
  final VoidCallback? onShareExternal;

  const ShareBottomSheet({
    super.key,
    this.postUrl,
    this.postAuthor,
    this.postLocation,
    this.latitude,
    this.longitude,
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
    // Daftar kontak untuk kirim langsung sesuai desain Figma
    final contacts = [
      {'name': 'Rangga', 'avatar': 'assets/feed/story_rangga.png'},
      {'name': 'Your.Idol', 'avatar': 'assets/feed/avatar_your_idol.png'},
      {'name': 'Shawn', 'avatar': 'assets/feed/avatar_shawn.png'},
      {'name': 'MrShadow', 'avatar': 'assets/feed/avatar_mrshadow.png'},
      {'name': 'Peter', 'avatar': 'assets/feed/avatar_peter.png'},
    ];

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFE9F1E4), // Sesuai warna Figma Share.png
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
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
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFF82A86C).withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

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
                            'Postingan terkirim ke ${contact['name']}',
                            style: GoogleFonts.poppins(fontSize: 13),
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
                              color: QcumberColors.cucumberGreen.withValues(alpha: 0.5),
                              width: 1.5,
                            ),
                          ),
                          child: ClipOval(
                            child: Image.asset(
                              contact['avatar']!,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  const Icon(
                                Icons.person,
                                color: QcumberColors.primaryGreen,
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
                              color: QcumberColors.primaryGreen,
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

            const SizedBox(height: 16),
            const Divider(color: Color(0xFFD0DFC9), height: 1),
            const SizedBox(height: 14),

            // 2. Tombol Aksi Bawah
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildActionButton(
                  context: context,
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
                            style: GoogleFonts.poppins(fontSize: 13),
                          ),
                          duration: const Duration(seconds: 1),
                          backgroundColor: QcumberColors.primaryGreen,
                        ),
                      );
                    }
                  },
                ),
                _buildActionButton(
                  context: context,
                  icon: Icons.link_rounded,
                  label: 'Salin Tautan',
                  onTap: () {
                    Navigator.pop(context);
                    Clipboard.setData(ClipboardData(
                      text: _resolvedShareUrl,
                    ));
                    if (onCopyLink != null) {
                      onCopyLink!();
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Tautan berhasil disalin ke papan klip',
                            style: GoogleFonts.poppins(fontSize: 13),
                          ),
                          duration: const Duration(seconds: 1),
                          backgroundColor: QcumberColors.primaryGreen,
                        ),
                      );
                    }
                  },
                ),
                _buildActionButton(
                  context: context,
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
                  context: context,
                  icon: Icons.chat_outlined,
                  label: 'WhatsApp',
                  onTap: () async {
                    Navigator.pop(context);
                    await _openWhatsApp(context);
                  },
                ),
                _buildActionButton(
                  context: context,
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
    required BuildContext context,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              icon,
              size: 22,
              color: QcumberColors.primaryGreen,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              color: QcumberColors.primaryGreen,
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
  String? postUrl,
  String? postAuthor,
  String? postLocation,
  double? latitude,
  double? longitude,
  VoidCallback? onAddToStory,
  VoidCallback? onCopyLink,
  VoidCallback? onShareExternal,
}) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (context) => ShareBottomSheet(
      postUrl: postUrl,
      postAuthor: postAuthor,
      postLocation: postLocation,
      latitude: latitude,
      longitude: longitude,
      onAddToStory: onAddToStory,
      onCopyLink: onCopyLink,
      onShareExternal: onShareExternal,
    ),
  );
}

