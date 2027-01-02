import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../firebase/auth_service.dart';
import '../firebase/notification_service.dart';
import '../firebase/post_service.dart';
import '../models/post_item.dart';
import '../mode_gelap_terang/theme_controller.dart';
import '../services/api_service.dart';
import '../theme/qcumber_colors.dart';
import '../widgets/location_picker_page.dart';
import '../widgets/popups/share_bottom_sheet.dart';
import '../widgets/post_card.dart';

/// Halaman Rincian Postingan & Komentar
/// Sesuai 100% dengan Figma Rincian Post & Comment.png & No Comment.png
/// Menggunakan pemanggilan aset gambar lokal (Image.asset)
class PostDetailPage extends StatefulWidget {
  final PostItem post;

  const PostDetailPage({super.key, required this.post});

  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  final TextEditingController _commentController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late List<Map<String, dynamic>> _comments;
  StreamSubscription<List<FirestoreComment>>? _commentsSub;

  String _formatRelativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit yang lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam yang lalu';
    return '${diff.inDays} hari yang lalu';
  }

  @override
  void initState() {
    super.initState();
    _comments = [];
    if (widget.post.isFromFirestore) {
      _subscribeFirestoreComments();
      return;
    }
    _loadCommentsFromApi();
  }

  void _subscribeFirestoreComments() {
    try {
      _commentsSub = PostService.instance
          .streamComments(widget.post.id)
          .listen((firestoreComments) {
        if (!mounted) return;
        if (firestoreComments.length > _activePost.commentCount) {
          PostRepository.incrementCommentLocal(
            widget.post.id,
            exactCount: firestoreComments.length,
          );
        }
        setState(() {
          _comments = firestoreComments
              .map((c) => {
                    'id': c.id,
                    'username': c.username,
                    'isVerified': true,
                    'timeAgo': _formatRelativeTime(c.createdAt),
                    'text': c.commentText,
                    'avatarUrl': c.userAvatarUrl,
                    'isLiked': false,
                    'replies': <Map<String, dynamic>>[],
                  })
              .toList();
        });
      }, onError: (_) {});
    } catch (_) {}
  }

  Future<void> _loadCommentsFromApi() async {
    final apiComments = await ApiService.fetchComments(widget.post.id);
    if (apiComments != null && apiComments.isNotEmpty && mounted) {
      setState(() {
        _comments = apiComments
            .map((c) => {
                  'id': c.id,
                  'username': c.username,
                  'isVerified': false,
                  'timeAgo': c.createdAt,
                  'text': c.commentText,
                  'avatarUrl': c.avatarUrl,
                  'isLiked': false,
                  'replies': <Map<String, dynamic>>[],
                })
            .toList();
      });
    }
  }

  @override
  void dispose() {
    _commentsSub?.cancel();
    _commentController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  PostItem get _activePost {
    for (final p in PostRepository.postsNotifier.value) {
      if (p.id == widget.post.id) return p;
    }
    return widget.post;
  }

  Future<void> _addComment() async {
    if (_activePost.disableComments) return;
    final text = _commentController.text.trim();
    if (text.isEmpty) return;

    final currentUser = AuthService.instance.currentUser;
    final userName = (currentUser?.displayName != null &&
            currentUser!.displayName!.isNotEmpty)
        ? currentUser.displayName!
        : ApiService.currentUserName;
    final avatarUrl = (currentUser?.photoURL != null &&
            currentUser!.photoURL!.isNotEmpty)
        ? currentUser.photoURL!
        : ApiService.currentUserPhotoUrl;

    setState(() {
      _comments.add({
        'id': 'c_${DateTime.now().millisecondsSinceEpoch}',
        'username': userName,
        'isVerified': true,
        'timeAgo': 'Baru saja',
        'text': text,
        'avatarUrl': avatarUrl,
        'isLiked': false,
        'replies': [],
      });
    });

    _commentController.clear();
    FocusScope.of(context).unfocus();

    if (widget.post.isFromFirestore) {
      try {
        await PostService.instance.addComment(
          postId: widget.post.id,
          ownerUid: widget.post.ownerUid,
          commentText: text,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Komentar berhasil dikirim!',
              style: TextStyle(color: Colors.white),
            ),
            backgroundColor: QcumberColors.primaryGreen,
            duration: Duration(seconds: 2),
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengirim komentar: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    final inRepo = PostRepository.postsNotifier.value
        .any((p) => p.id == widget.post.id);
    if (inRepo) {
      PostRepository.incrementCommentLocal(widget.post.id);
    } else {
      setState(() {
        widget.post.commentCount += 1;
      });
    }

    final saved = await ApiService.createComment(
      postId: widget.post.id,
      commentText: text,
    );

    NotificationService.instance.recordActivity(
      title: 'Komentar baru terkirim',
      body: 'Pada postingan ${widget.post.username}: "$text"',
      type: 'comment',
      targetId: widget.post.id,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved
              ? 'Komentar berhasil dikirim ke MySQL!'
              : 'Komentar tampil lokal (server MySQL belum aktif).',
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: saved
            ? QcumberColors.primaryGreen
            : const Color(0xFFB45309),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeController.instance.isDarkMode;
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF25281E) : QcumberColors.white,
      body: Stack(
        children: [
          // 1. Efek Latar Radial Glow
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF25281E) : QcumberColors.white,
                gradient: isDark
                    ? QcumberColors.darkModeGradient
                    : QcumberColors.backgroundGlow,
              ),
            ),
          ),

          // 2. Konten Utama (Header, Postingan, Utas Komentar)
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                // Header Rincian Post (Sesuai Rincian Post & Comment.png)
                _buildHeader(context),

                // Area Scroll Postingan & Komentar
                Expanded(
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    padding: const EdgeInsets.only(bottom: 90),
                    child: ValueListenableBuilder<List<PostItem>>(
                      valueListenable: PostRepository.postsNotifier,
                      builder: (context, _, _) {
                        final activePost = _activePost;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Kartu Postingan Utama
                            PostCard(
                              post: activePost,
                              onShareTap: () {
                                showShareBottomSheet(
                                  context,
                                  postAuthor: activePost.username,
                                  postUrl: activePost.shareableMapUrl,
                                  postLocation: activePost.displayLocation,
                                  latitude: activePost.latitude,
                                  longitude: activePost.longitude,
                                  onShared: () {
                                    final inRepo = PostRepository
                                        .postsNotifier.value
                                        .any((p) => p.id == activePost.id);
                                    if (inRepo) {
                                      PostRepository.incrementShare(
                                        activePost.id,
                                      );
                                    } else {
                                      setState(() {
                                        activePost.shareCount += 1;
                                      });
                                    }
                                  },
                                );
                              },
                            ),

                            // Info Lokasi & Pintasan OpenStreetMap
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20.0,
                                vertical: 4.0,
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () {
                                  LocationPickerPage.openViewer(
                                    context,
                                    latitude: activePost.latitude,
                                    longitude: activePost.longitude,
                                    locationName: activePost.displayLocation,
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF1A2217)
                                        : const Color(0xFFE9F1E4),
                                    borderRadius: BorderRadius.circular(14),
                                    border: isDark
                                        ? Border.all(
                                            color: const Color(0xFF3D5234),
                                          )
                                        : null,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.map_outlined,
                                        color: ThemeController
                                            .instance.primaryTextColor,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              activePost.displayLocation,
                                              style: GoogleFonts.poppins(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: ThemeController
                                                    .instance.primaryTextColor,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            if (activePost.hasCoordinates)
                                              Text(
                                                'Koordinat: ${activePost.formattedCoordinates}',
                                                style: GoogleFonts.poppins(
                                                  fontSize: 11,
                                                  color: ThemeController
                                                      .instance
                                                      .secondaryTextColor,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        'Lihat Peta',
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: ThemeController
                                              .instance.primaryTextColor,
                                        ),
                                      ),
                                      const SizedBox(width: 2),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        color: ThemeController
                                            .instance.primaryTextColor,
                                        size: 18,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 12),
                            const Divider(
                              color: Color(0xFFD4DDD6),
                              thickness: 1,
                              indent: 20,
                              endIndent: 20,
                            ),
                            const SizedBox(height: 14),

                            // Daftar Komentar atau Status "Belum ada komentar"
                            _comments.isEmpty
                                ? _buildEmptyCommentState()
                                : _buildCommentThreadList(),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 3. Floating Bottom Input Bar "Komentar" (Sesuai Figma)
          Positioned(
            left: 20,
            right: 20,
            bottom: 20,
            child: SafeArea(
              top: false,
              child: ValueListenableBuilder<List<PostItem>>(
                valueListenable: PostRepository.postsNotifier,
                builder: (context, _, _) => _buildCommentInputBar(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Header halaman rincian dengan judul Qcumber dan tombol kembali
  Widget _buildHeader(BuildContext context) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: isDark
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF39522F), Color(0xFF283920)],
              )
            : QcumberColors.headerGradient,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: theme.primaryTextColor,
              size: 24,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          Text(
            'Qcumber',
            style: GoogleFonts.poppins(
              fontSize: 34,
              fontWeight: FontWeight.w600,
              color: theme.primaryTextColor,
            ),
          ),
          const SizedBox(width: 40),
        ],
      ),
    );
  }

  /// Tampilan jika belum ada komentar (Sesuai No Comment.png)
  Widget _buildEmptyCommentState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 48),
      alignment: Alignment.center,
      child: Text(
        'Belum ada komentar',
        style: GoogleFonts.poppins(
          fontSize: 18,
          fontWeight: FontWeight.w500,
          color: QcumberColors.cucumberGreen,
        ),
      ),
    );
  }

  /// Daftar komentar berurutan dan balasan bersarang (Sesuai Rincian Post & Comment.png)
  Widget _buildCommentThreadList() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: _comments.map((comment) {
          final List replies = comment['replies'] as List? ?? [];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Komentar Utama
              _buildCommentItem(comment, isReply: false),

              // Balasan Bersarang dengan Garis Pohon Kiri
              if (replies.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(left: 36.0, top: 12.0),
                  child: Column(
                    children: replies.map((reply) {
                      return _buildCommentItem(
                        reply as Map<String, dynamic>,
                        isReply: true,
                      );
                    }).toList(),
                  ),
                ),
              ],
              const SizedBox(height: 18),
            ],
          );
        }).toList(),
      ),
    );
  }

  /// Komponen satu komentar
  Widget _buildAvatarWidget(String path, {double size = 36}) {
    final fallback = Container(
      width: size,
      height: size,
      color: const Color(0xFFDDE8D5),
      child: Icon(Icons.person, size: size * 0.56, color: const Color(0xFF165540)),
    );
    if (path.trim().isEmpty) {
      return fallback;
    }
    if (path.startsWith('data:image/')) {
      try {
        final commaIdx = path.indexOf(',');
        final b64 = commaIdx >= 0 ? path.substring(commaIdx + 1) : path;
        return Image.memory(
          base64Decode(b64),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => fallback,
        );
      } catch (_) {
        return fallback;
      }
    }
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return Image.network(
        path,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    }
    if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    }
    return Image.file(
      File(path),
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => fallback,
    );
  }

  Widget _buildCommentItem(Map<String, dynamic> item, {required bool isReply}) {
    final bool isLiked = item['isLiked'] as bool? ?? false;
    final avatarSize = isReply ? 30.0 : 36.0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Avatar Bulat (mendukung foto Google https & aset lokal)
        Container(
          width: avatarSize,
          height: avatarSize,
          decoration: const BoxDecoration(shape: BoxShape.circle),
          child: ClipOval(
            child: _buildAvatarWidget(
              (item['avatarUrl'] ?? '').toString(),
              size: avatarSize,
            ),
          ),
        ),
        const SizedBox(width: 10),

        // Isi Komentar
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    item['username'],
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: ThemeController.instance.primaryTextColor,
                    ),
                  ),
                  if (item['isVerified'] == true) ...[
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.check_circle_rounded,
                      color: QcumberColors.cucumberGreen,
                      size: 14,
                    ),
                  ],
                  const SizedBox(width: 8),
                  Text(
                    item['timeAgo'],
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: ThemeController.instance.secondaryTextColor.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),

              Text(
                item['text'],
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: ThemeController.instance.secondaryTextColor,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 6),

              Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        item['isLiked'] = !isLiked;
                      });
                    },
                    child: Icon(
                      isLiked
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 16,
                      color: isLiked
                          ? Colors.redAccent
                          : ThemeController.instance.secondaryTextColor,
                    ),
                  ),
                  const SizedBox(width: 16),
                  GestureDetector(
                    onTap: () {
                      _commentController.text = '@${item['username']} ';
                    },
                    child: Icon(
                      Icons.mode_comment_outlined,
                      size: 15,
                      color: ThemeController.instance.secondaryTextColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Floating Comment Input Bar berbentuk kapsul abu-abu sesuai Figma
  Widget _buildCommentInputBar() {
    if (_activePost.disableComments) {
      return Container(
        height: 50,
        decoration: BoxDecoration(
          color: const Color(0xFFD6DFD8),
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.comments_disabled_outlined,
              size: 18,
              color: Colors.black54,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Komentar ditutup oleh pemilik postingan',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Colors.black54,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: const Color(0xFFD6DFD8),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          // Avatar Pengguna (selaras dengan akun login)
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(shape: BoxShape.circle),
            child: ClipOval(
              child: _buildAvatarWidget(
                (AuthService.instance.currentUser?.photoURL?.isNotEmpty == true)
                    ? AuthService.instance.currentUser!.photoURL!
                    : ApiService.currentUserPhotoUrl,
                size: 32,
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Field Tulis Komentar
          Expanded(
            child: TextField(
              controller: _commentController,
              textInputAction: TextInputAction.send,
              style: GoogleFonts.poppins(fontSize: 14, color: Colors.black87),
              decoration: InputDecoration(
                hintText: 'Komentar',
                hintStyle: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  color: Colors.black54,
                ),
                border: InputBorder.none,
                isDense: true,
              ),
              onSubmitted: (_) => _addComment(),
            ),
          ),

          // Tombol Galeri & Kirim
          IconButton(
            icon: const Icon(
              Icons.image_outlined,
              color: Colors.black54,
              size: 24,
            ),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Buka galeri untuk menambahkan gambar komentar',
                  ),
                  backgroundColor: QcumberColors.primaryGreen,
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(
              Icons.send_rounded,
              color: QcumberColors.primaryGreen,
              size: 22,
            ),
            onPressed: _addComment,
          ),
        ],
      ),
    );
  }
}
