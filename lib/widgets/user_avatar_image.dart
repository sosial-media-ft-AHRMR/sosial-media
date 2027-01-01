import 'dart:convert';

import 'package:flutter/material.dart';

import '../theme/qcumber_colors.dart';

/// Helper tampilan avatar yang otomatis mendukung data URI base64 (`data:image/...`),
/// URL jaringan (Google/Firebase), maupun aset lokal (`assets/...`) dengan fallback ikon profil bersih.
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

    if (trimmed.startsWith('data:image/')) {
      try {
        final commaIdx = trimmed.indexOf(',');
        final b64 = commaIdx >= 0 ? trimmed.substring(commaIdx + 1) : trimmed;
        final bytes = base64Decode(b64);
        return ClipOval(
          child: Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => fallback(),
          ),
        );
      } catch (_) {
        return ClipOval(child: fallback());
      }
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

