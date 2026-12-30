import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'apk_download_helper_stub.dart'
    if (dart.library.js_interop) 'apk_download_helper_web.dart';

/// Banner unduhan APK Android yang hanya tampil saat aplikasi dijalankan di Web.
class ApkDownloadBanner extends StatelessWidget {
  const ApkDownloadBanner({super.key});

  /// Link utama ke GitHub Releases.
  static const String githubReleasesUrl =
      'https://github.com/sosial-media-ft-AHRMR/sosial-media/releases/latest';

  /// Link mirror Google Drive (isi dengan link share Google Drive APK setelah di-upload).
  static const String googleDriveUrl = '';

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F9F4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF165540).withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.android, color: Color(0xFF165540), size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pakai di Android? Download APK',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF165540),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => openExternalUrl(githubReleasesUrl),
                  icon: const Icon(Icons.download_rounded, size: 16),
                  label: const Text(
                    'GitHub Releases',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF165540),
                    side: const BorderSide(color: Color(0xFF165540)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              if (googleDriveUrl.isNotEmpty) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => openExternalUrl(googleDriveUrl),
                    icon: const Icon(Icons.add_to_drive_rounded, size: 16),
                    label: const Text(
                      'Google Drive',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF165540),
                      side: const BorderSide(color: Color(0xFF165540)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
