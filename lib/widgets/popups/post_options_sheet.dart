import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../laporkan_masalah/laporkan_masalah_page.dart';
import '../../mode_gelap_terang/theme_controller.dart';
import '../../models/post_item.dart';
import '../../profil/my_profile_page.dart';
import '../../profil/user_profil_page.dart';
import '../../services/api_service.dart';
import '../../theme/qcumber_colors.dart';
import '../location_picker_page.dart';
import 'share_bottom_sheet.dart';

/// Mengecek apakah [post] dimiliki oleh pengguna yang sedang login.
bool isPostOwnedByCurrentUser(PostItem post) {
  String? myUid;
  try {
    myUid = FirebaseAuth.instance.currentUser?.uid;
  } catch (_) {}
  if (myUid == null || myUid.isEmpty) {
    final fallbackUid = ApiService.currentUserUid.trim();
    if (fallbackUid.isNotEmpty) myUid = fallbackUid;
  }

  final postOwnerUid = (post.ownerUid ?? '').trim();
  if (myUid != null && myUid.isNotEmpty && postOwnerUid.isNotEmpty) {
    return postOwnerUid == myUid;
  }

  String myName = ApiService.currentUserName.trim();
  try {
    final displayName = FirebaseAuth.instance.currentUser?.displayName?.trim();
    if (displayName != null && displayName.isNotEmpty) {
      myName = displayName;
    }
  } catch (_) {}
  return myName.isNotEmpty &&
      post.username.trim().toLowerCase() == myName.toLowerCase();
}

/// Membuka halaman profil pemilik [post] (profil sendiri atau profil pengguna lain).
void navigateToPostAuthorProfile(BuildContext context, PostItem post) {
  if (isPostOwnedByCurrentUser(post)) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const MyProfilePage(showBackButton: true),
      ),
    );
    return;
  }

  final uid = (post.ownerUid ?? '').trim();
  final cleanHandle =
      '@${post.username.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '')}';
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => UserProfilePage(
        creatorData: {
          'uid': uid,
          'isRealUser': uid.isNotEmpty,
          'username': post.username,
          'handle': cleanHandle,
          'avatarUrl': post.userAvatarUrl,
          'subtitle': post.displayLocation,
          'isVerified': post.isVerified,
        },
        showBackButton: true,
      ),
    ),
  );
}

/// Menampilkan menu titik tiga (kebab) yang berbeda antara postingan sendiri vs orang lain.
void showPostOptionsSheet(BuildContext context, PostItem post) {
  final isMine = isPostOwnedByCurrentUser(post);
  final theme = ThemeController.instance;
  final isDark = theme.isDarkMode;
  final sheetBg = isDark ? const Color(0xFF1E2219) : Colors.white;
  final textColor = theme.primaryTextColor;
  final accentColor =
      isDark ? QcumberColors.limeGreen : QcumberColors.primaryGreen;

  showModalBottomSheet<void>(
    context: context,
    backgroundColor: sheetBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 8),
          child: Wrap(
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF82A86C).withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              if (isMine) ...[
                ListTile(
                  leading: Icon(Icons.edit_outlined, color: accentColor),
                  title: Text(
                    'Edit Postingan',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: textColor,
                    ),
                  ),
                  subtitle: Text(
                    'Caption, lokasi, bagikan & komentar',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _showEditPostSheet(context, post);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.redAccent,
                  ),
                  title: Text(
                    'Hapus Postingan',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.redAccent,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _confirmDeletePost(context, post);
                  },
                ),
              ] else ...[
                ListTile(
                  leading: Icon(
                    post.isSaved
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    color: accentColor,
                  ),
                  title: Text(
                    post.isSaved
                        ? 'Hapus dari Bookmark'
                        : 'Simpan ke Bookmark',
                    style: GoogleFonts.poppins(fontSize: 14, color: textColor),
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    final inRepo = PostRepository.postsNotifier.value
                        .any((p) => p.id == post.id);
                    if (inRepo) {
                      PostRepository.toggleSave(post.id);
                    } else {
                      post.isSaved = !post.isSaved;
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          post.isSaved
                              ? 'Postingan disimpan ke Bookmark'
                              : 'Dihapus dari Bookmark',
                        ),
                        backgroundColor: QcumberColors.primaryGreen,
                        duration: const Duration(seconds: 1),
                      ),
                    );
                  },
                ),
                if (!post.disableShare) ...[
                  ListTile(
                    leading: Icon(Icons.send_rounded, color: accentColor),
                    title: Text(
                      'Bagikan Postingan',
                      style:
                          GoogleFonts.poppins(fontSize: 14, color: textColor),
                    ),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      showShareBottomSheet(
                        context,
                        postAuthor: post.username,
                        postUrl: 'https://qcumber.app/post/${post.id}',
                      );
                    },
                  ),
                  ListTile(
                    leading: Icon(Icons.link_rounded, color: accentColor),
                    title: Text(
                      'Salin Tautan',
                      style:
                          GoogleFonts.poppins(fontSize: 14, color: textColor),
                    ),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      Clipboard.setData(
                        ClipboardData(
                          text: 'https://qcumber.app/post/${post.id}',
                        ),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Tautan postingan berhasil disalin'),
                          backgroundColor: QcumberColors.primaryGreen,
                          duration: Duration(seconds: 1),
                        ),
                      );
                    },
                  ),
                ],
                ListTile(
                  leading: Icon(
                    Icons.person_outline_rounded,
                    color: accentColor,
                  ),
                  title: Text(
                    'Lihat Profil ${post.username}',
                    style: GoogleFonts.poppins(fontSize: 14, color: textColor),
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    navigateToPostAuthorProfile(context, post);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.report_problem_outlined,
                    color: Colors.redAccent,
                  ),
                  title: Text(
                    'Laporkan Postingan',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Colors.redAccent,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const LaporkanMasalahPage(),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

Future<void> _confirmDeletePost(BuildContext context, PostItem post) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        'Hapus Postingan?',
        style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 16),
      ),
      content: Text(
        'Postingan ini akan dihapus secara permanen dari beranda dan profil Anda.',
        style: GoogleFonts.poppins(fontSize: 13.5),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(
            'Batal',
            style: GoogleFonts.poppins(color: Colors.grey[700]),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(
            'Hapus',
            style: GoogleFonts.poppins(
              color: Colors.redAccent,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  if (confirmed != true || !context.mounted) return;
  try {
    await PostRepository.deletePost(post);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Postingan berhasil dihapus'),
        backgroundColor: QcumberColors.primaryGreen,
        duration: Duration(seconds: 2),
      ),
    );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Gagal menghapus postingan: $e'),
        backgroundColor: Colors.redAccent,
      ),
    );
  }
}

void _showEditPostSheet(BuildContext context, PostItem post) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor:
        ThemeController.instance.isDarkMode ? const Color(0xFF1E2219) : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => _EditPostSheetContent(
      post: post,
      parentContext: context,
    ),
  );
}

class _EditPostSheetContent extends StatefulWidget {
  final PostItem post;
  final BuildContext parentContext;

  const _EditPostSheetContent({
    required this.post,
    required this.parentContext,
  });

  @override
  State<_EditPostSheetContent> createState() => _EditPostSheetContentState();
}

class _EditPostSheetContentState extends State<_EditPostSheetContent> {
  late final TextEditingController _captionController;
  late final TextEditingController _locationController;
  double? _pickedLat;
  double? _pickedLng;
  late bool _disableShare;
  late bool _disableComments;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _captionController = TextEditingController(text: widget.post.caption);
    _locationController =
        TextEditingController(text: widget.post.displayLocation);
    _pickedLat = widget.post.latitude;
    _pickedLng = widget.post.longitude;
    _disableShare = widget.post.disableShare;
    _disableComments = widget.post.disableComments;
  }

  @override
  void dispose() {
    _captionController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final textColor = theme.primaryTextColor;
    final subColor = theme.secondaryTextColor;
    final accentColor =
        isDark ? QcumberColors.limeGreen : QcumberColors.primaryGreen;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF82A86C).withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Edit Postingan',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: accentColor,
              ),
            ),
            const SizedBox(height: 14),

            // 1. Ganti Caption
            Text(
              'Caption',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _captionController,
              maxLines: 3,
              style: GoogleFonts.poppins(fontSize: 14, color: textColor),
              decoration: InputDecoration(
                hintText: 'Tulis caption...',
                hintStyle: GoogleFonts.poppins(color: subColor),
                contentPadding: const EdgeInsets.all(12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: accentColor, width: 1.8),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // 2. Ganti Lokasi
            Text(
              'Lokasi',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _locationController,
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      color: textColor,
                    ),
                    decoration: InputDecoration(
                      prefixIcon: Icon(
                        Icons.location_on_outlined,
                        color: accentColor,
                        size: 20,
                      ),
                      hintText: 'Masukkan lokasi...',
                      hintStyle: GoogleFonts.poppins(color: subColor),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            BorderSide(color: accentColor, width: 1.8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Pilih di Peta',
                  onPressed: () async {
                    final picked = await LocationPickerPage.pick(
                      context,
                      initialLatitude: _pickedLat,
                      initialLongitude: _pickedLng,
                      initialLocationName: _locationController.text.trim(),
                    );
                    if (picked != null && mounted) {
                      setState(() {
                        _pickedLat = (picked['latitude'] as num?)?.toDouble();
                        _pickedLng = (picked['longitude'] as num?)?.toDouble();
                        final name = (picked['location_name'] ?? '').toString();
                        if (name.isNotEmpty) {
                          _locationController.text = name;
                        }
                      });
                    }
                  },
                  icon: Icon(Icons.map_outlined, color: accentColor),
                  style: IconButton.styleFrom(
                    side: BorderSide(
                      color: accentColor.withValues(alpha: 0.4),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 3. Pengaturan Jangan Dibagikan & Tutup Komentar
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: QcumberColors.primaryGreen,
              title: Text(
                'Jangan dibagikan',
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: textColor,
                ),
              ),
              subtitle: Text(
                'Nonaktifkan tombol bagikan dan salin tautan',
                style: GoogleFonts.poppins(fontSize: 11.5, color: subColor),
              ),
              value: _disableShare,
              onChanged: (v) => setState(() => _disableShare = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: QcumberColors.primaryGreen,
              title: Text(
                'Tutup komentar',
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: textColor,
                ),
              ),
              subtitle: Text(
                'Pengguna tidak dapat menambahkan komentar baru',
                style: GoogleFonts.poppins(fontSize: 11.5, color: subColor),
              ),
              value: _disableComments,
              onChanged: (v) => setState(() => _disableComments = v),
            ),
            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: _isSaving
                    ? null
                    : () async {
                        setState(() => _isSaving = true);
                        final newCaption = _captionController.text.trim();
                        final newLoc = _locationController.text.trim().isEmpty
                            ? 'Indonesia'
                            : _locationController.text.trim();
                        try {
                          await PostRepository.updatePost(
                            post: widget.post,
                            caption: newCaption.isEmpty
                                ? widget.post.caption
                                : newCaption,
                            location: newLoc,
                            latitude: _pickedLat,
                            longitude: _pickedLng,
                            disableShare: _disableShare,
                            disableComments: _disableComments,
                          );
                          if (!mounted || !context.mounted) return;
                          Navigator.pop(context);
                          if (!widget.parentContext.mounted) return;
                          ScaffoldMessenger.of(widget.parentContext)
                              .showSnackBar(
                            const SnackBar(
                              content: Text('Postingan diperbarui'),
                              backgroundColor: QcumberColors.primaryGreen,
                              duration: Duration(seconds: 2),
                            ),
                          );
                        } catch (e) {
                          if (mounted) setState(() => _isSaving = false);
                          if (!widget.parentContext.mounted) return;
                          ScaffoldMessenger.of(widget.parentContext)
                              .showSnackBar(
                            SnackBar(
                              content: Text('Gagal memperbarui: $e'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: QcumberColors.primaryGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'Simpan Perubahan',
                        style: GoogleFonts.poppins(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
