import 'package:flutter/material.dart';

import '../theme/qcumber_colors.dart';

/// Helper tampilan avatar yang otomatis mendukung URL jaringan (Google/Firebase)
/// maupun aset lokal (`assets/...`) dengan fallback ikon profil bersih.
class UserAvatarImage extends StatelessWidget {
  final String imageUrl;
  final double size;
  final Color? backgroundColor;
  final Color? iconColor;
  final double? iconSize;

  const UserAvatarImage({
    super.key,
    required this.imageUrl,
    required this.size,
    this.backgroundColor,
    this.iconColor,
    this.iconSize,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = imageUrl.trim();
    final bg = backgroundColor ?? const Color(0xFFDEEBCE);
    final ic = iconColor ?? QcumberColors.primaryGreen;
    final iSize = iconSize ?? size * 0.52;

    Widget fallback() => Container(
          width: size,
          height: size,
          color: bg,
          alignment: Alignment.center,
          child: Icon(Icons.person, color: ic, size: iSize),
        );

    if (trimmed.isEmpty) {
      return ClipOval(child: fallback());
    }

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return ClipOval(
        child: Image.network(
          trimmed,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => fallback(),
        ),
      );
    }

    return ClipOval(
      child: Image.asset(
        trimmed,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback(),
      ),
    );
  }
}

