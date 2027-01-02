import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../firebase/post_service.dart';
import '../firebase/social_service.dart';
import '../mode_gelap_terang/theme_controller.dart';
import '../models/post_item.dart';
import '../pembuatan_feed/post_detail_page.dart';
import '../screens/chat_room_screen.dart';
import '../theme/qcumber_colors.dart';
import '../widgets/popups/post_options_sheet.dart';
import '../widgets/popups/share_bottom_sheet.dart';
import '../widgets/post_card.dart';
import '../widgets/user_avatar_image.dart';

/// Halaman Profil Pengguna
/// - Mendukung akun asli Cloud Firestore (Follow/Unfollow atomik real-time, jumlah pengikut live, & tombol Kirim Pesan)
/// - Tetap mendukung tampilan profil contoh Figma saat tidak memiliki `uid`.
class UserProfilePage extends StatefulWidget {
  final Map<String, dynamic>? creatorData;
  final bool showBackButton;

  const UserProfilePage({
    super.key,
    this.creatorData,
    this.showBackButton = true,
  });

  @override
  State<UserProfilePage> createState() => _UserProfilePageState();
}

class _UserProfilePageState extends State<UserProfilePage> {
  late bool _isFollowing;
  bool _isPendingFollow = false;
  AppUserProfile? _liveProfile;
  List<PostItem> _userFirestorePosts = [];

  StreamSubscription<AppUserProfile?>? _profileSub;
  StreamSubscription<bool>? _followSub;
  StreamSubscription<List<QueryDocumentSnapshot<Map<String, dynamic>>>>?
      _userPostsSub;

  String get _peerUid => (widget.creatorData?['uid'] ?? '').toString().trim();
  bool get _isRealUser =>
      widget.creatorData?['isRealUser'] == true && _peerUid.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _isFollowing = widget.creatorData?['isFollowing'] ?? false;
    _subscribeLive();
  }

  void _subscribeLive() {
    if (!_isRealUser) return;
    try {
      _profileSub =
          SocialService.instance.streamUserProfile(_peerUid).listen((profile) {
        if (mounted && profile != null) {
          setState(() => _liveProfile = profile);
        }
      }, onError: (_) {});

      final myUid = SocialService.instance.currentUid;
      if (myUid != null && myUid.isNotEmpty && myUid != _peerUid) {
        _followSub = SocialService.instance
            .streamIsFollowing(myUid: myUid, targetUid: _peerUid)
            .listen((following) {
          if (mounted) {
            setState(() => _isFollowing = following);
          }
        }, onError: (_) {});
      }

      _userPostsSub =
          PostService.instance.streamUserPosts(_peerUid).listen((docs) async {
        final ids = docs.map((d) => d.id).toList();
        final results = myUid != null && myUid.isNotEmpty
            ? await Future.wait([
                PostService.instance.fetchLikedPostIds(myUid, ids),
                PostService.instance.fetchSavedPostIds(myUid, ids),
              ])
            : [<String>{}, <String>{}];
        final likedIds = results[0];
        final savedIds = results[1];
        if (!mounted) return;
        setState(() {
          _userFirestorePosts = docs
              .map((doc) => PostRepository.fromFirestoreDoc(
                    doc,
                    isLiked: likedIds.contains(doc.id),
                    isSaved: savedIds.contains(doc.id),
                  ))
              .toList();
        });
      }, onError: (_) {});
    } catch (_) {}
  }

  @override
  void dispose() {
    _profileSub?.cancel();
    _followSub?.cancel();
    _userPostsSub?.cancel();
    super.dispose();
  }

  Future<void> _toggleFollow() async {
    final name = _liveProfile?.name ?? widget.creatorData?['username'] ?? 'Qcumber';

    if (!_isRealUser) {
      setState(() => _isFollowing = !_isFollowing);
      _showSnack(_isFollowing
          ? 'Sekarang Anda mengikuti $name'
          : 'Berhenti mengikuti $name');
      return;
    }

    final myUid = SocialService.instance.currentUid;
    if (myUid == null || myUid.isEmpty) {
      _showSnack('Silakan login terlebih dahulu.', isError: true);
      return;
    }
    if (myUid == _peerUid || _isPendingFollow) return;

    setState(() => _isPendingFollow = true);
    try {
      final nowFollowing = await SocialService.instance.toggleFollow(
        myUid: myUid,
        targetUid: _peerUid,
      );
      if (mounted) {
        setState(() => _isFollowing = nowFollowing);
        _showSnack(nowFollowing
            ? 'Sekarang Anda mengikuti $name'
            : 'Berhenti mengikuti $name');
      }
    } catch (_) {
      if (mounted) {
        _showSnack('Gagal memperbarui status follow. Cek koneksi / aturan Firestore.',
            isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isPendingFollow = false);
      }
    }
  }

  void _openChat() {
    final data = widget.creatorData ?? {};
    final username = _liveProfile?.name ?? (data['username'] ?? 'Teman').toString();
    final handle = _liveProfile?.username ?? (data['handle'] ?? '').toString();
    final avatarUrl =
        _liveProfile?.photoUrl ?? (data['avatarUrl'] ?? '').toString();
    final myUid = SocialService.instance.currentUid;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatRoomScreen(
          contactName: username,
          avatarAsset: avatarUrl,
          peerUid: (_isRealUser && myUid != null && _peerUid != myUid)
              ? _peerUid
              : null,
          peerUsername: handle,
        ),
      ),
    );
  }

  void _shareProfile() {
    final handle =
        _liveProfile?.username ?? widget.creatorData?['handle'] ?? '@qcumber';
    showShareBottomSheet(
      context,
      title: 'Bagikan profil $handle',
      postAuthor: handle,
      postUrl: 'https://qcumber.app/$handle',
      isProfile: true,
    );
  }

  Widget _buildCoverImage(String path) {
    final fallback = Container(
      color: const Color(0xFF468812),
    );
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      return fallback;
    }
    if (trimmed.startsWith('data:image/')) {
      try {
        final commaIdx = trimmed.indexOf(',');
        final b64 = commaIdx >= 0 ? trimmed.substring(commaIdx + 1) : trimmed;
        return Image.memory(
          base64Decode(b64),
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => fallback,
        );
      } catch (_) {
        return fallback;
      }
    }
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return Image.network(
        trimmed,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    }
    if (trimmed.startsWith('assets/')) {
      return Image.asset(
        trimmed,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    }
    return Image.file(
      File(trimmed),
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => fallback,
    );
  }

  void _showSnack(String text, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          text,
          style: GoogleFonts.poppins(fontSize: 13, color: Colors.white),
        ),
        backgroundColor:
            isError ? Colors.red.shade700 : const Color(0xFF165540),
        duration: const Duration(milliseconds: 1400),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeController.instance,
      builder: (context, _) {
        final data = widget.creatorData ?? {};
    final String username =
        _liveProfile?.name ?? (data['username'] ?? 'Qcumber').toString();
    final String handle =
        _liveProfile?.username ?? (data['handle'] ?? '@qcumber').toString();
    final String bio = _liveProfile?.bio ??
        (data['bio'] ??
                'Lorem ipsum dolor sit amet, consectetur adipiscing elit.')
            .toString();
    final String avatarUrl = _liveProfile?.photoUrl ??
        (data['avatarUrl'] ?? 'assets/feed/avatar_qcumber.jpg').toString();
    final String coverUrl = (_liveProfile?.coverUrl.isNotEmpty == true)
        ? _liveProfile!.coverUrl
        : (data['coverUrl'] ?? 'assets/feed/qcumber_cover.png').toString();
    final String followers = _liveProfile != null
        ? '${_liveProfile!.followersCount}'
        : (data['followers'] ?? '20RB').toString();
    final String following = _liveProfile != null
        ? '${_liveProfile!.followingCount}'
        : (data['following'] ?? '0').toString();

    final myUid = SocialService.instance.currentUid;
    final bool isSelf = _isRealUser && myUid != null && _peerUid == myUid;

    final String? fallbackImageUrl = data['postImageUrl']?.toString();

    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final primaryText = theme.primaryTextColor;
    final subText = theme.secondaryTextColor;
    final secondaryText =
        isDark ? QcumberColors.limeGreen : const Color(0xFF165540);
    final topPadding = MediaQuery.of(context).padding.top;
    final backBtnTop = topPadding > 0 ? topPadding + 6 : 32.0;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F140D) : Colors.white,
      body: SizedBox(
        width: double.infinity,
        height: double.infinity,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Header Banner & Identitas Stack
              SizedBox(
                height: 275,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: 184,
                      child: _buildCoverImage(coverUrl),
                    ),
                    if (widget.showBackButton)
                      Positioned(
                        top: backBtnTop,
                        left: 20,
                        child: GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: (isDark
                                      ? const Color(0xFF25281E)
                                      : const Color(0xFFA5C284))
                                  .withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: Icon(
                                Icons.chevron_left_rounded,
                                color: primaryText,
                                size: 32,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 175,
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: isDark
                                ? const [
                                    Color(0xFF394631),
                                    Color(0xFF2D3326),
                                  ]
                                : const [
                                    Color(0xFFB4CBA8),
                                    Color(0xFFD6E3CE),
                                  ],
                          ),
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(30),
                            topRight: Radius.circular(30),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 138,
                      left: 24,
                      child: Container(
                        width: 130,
                        height: 130,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color:
                                isDark ? const Color(0xFF2D3326) : Colors.white,
                            width: 4,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: UserAvatarImage(
                          imageUrl: avatarUrl,
                          size: 122,
                          backgroundColor: isDark
                              ? const Color(0xFF394631)
                              : const Color(0xFFDEEBCE),
                          iconColor: primaryText,
                          iconSize: 60,
                        ),
                      ),
                    ),
                    Positioned(
                      top: 195,
                      left: 172,
                      right: 20,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            username,
                            style: GoogleFonts.poppins(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              color: primaryText,
                              letterSpacing: -0.5,
                              height: 1.1,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            handle,
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w400,
                              color: subText,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Konten Profil Lanjutan
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: isDark
                        ? const [
                            Color(0xFF2D3326),
                            Color(0xFF25281E),
                            Color(0xFF25281E),
                            Color(0xFF1E2119),
                          ]
                        : const [
                            Color(0xFFD6E3CE),
                            Color(0xFFEBF1E8),
                            Color(0xFFFFFFFF),
                            Color(0xFFFFFFFF),
                          ],
                    stops: const [0.0, 0.25, 0.65, 1.0],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 18),
                          Text(
                            bio,
                            style: GoogleFonts.poppins(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w400,
                              color: subText,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 12),
                          RichText(
                            text: TextSpan(
                              style: GoogleFonts.poppins(color: primaryText),
                              children: [
                                TextSpan(
                                  text: followers,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16.5,
                                  ),
                                ),
                                const TextSpan(
                                  text: ' Pengikut    ',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w400,
                                    fontSize: 15,
                                  ),
                                ),
                                TextSpan(
                                  text: following,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16.5,
                                  ),
                                ),
                                const TextSpan(
                                  text: ' Diikuti',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w400,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),

                          // 3. Tombol Aksi: Ikuti / Diikuti, Kirim Pesan, & Bagikan Profil
                          Row(
                            children: [
                              if (!isSelf) ...[
                                Expanded(
                                  child: GestureDetector(
                                    onTap:
                                        _isPendingFollow ? null : _toggleFollow,
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 200),
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: _isFollowing
                                            ? Colors.transparent
                                            : const Color(0xFF165540),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: secondaryText,
                                          width: 1.2,
                                        ),
                                      ),
                                      child: Center(
                                        child: _isPendingFollow
                                            ? SizedBox(
                                                width: 16,
                                                height: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: _isFollowing
                                                      ? secondaryText
                                                      : Colors.white,
                                                ),
                                              )
                                            : Text(
                                                _isFollowing
                                                    ? 'Diikuti'
                                                    : 'Ikuti',
                                                style: GoogleFonts.poppins(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: _isFollowing
                                                      ? secondaryText
                                                      : Colors.white,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: _openChat,
                                    child: Container(
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? const Color(0xFF394631)
                                            : const Color(0xFFE2EDE0),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: secondaryText,
                                          width: 1.2,
                                        ),
                                      ),
                                      child: Center(
                                        child: Text(
                                          'Pesan',
                                          style: GoogleFonts.poppins(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: secondaryText,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                child: GestureDetector(
                                  onTap: _shareProfile,
                                  child: Container(
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: secondaryText,
                                        width: 1.2,
                                      ),
                                    ),
                                    child: Center(
                                      child: Text(
                                        'Bagikan',
                                        style: GoogleFonts.poppins(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w500,
                                          color: secondaryText,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    ValueListenableBuilder<List<PostItem>>(
                      valueListenable: PostRepository.postsNotifier,
                      builder: (context, allRepoPosts, _) {
                        final posts = <PostItem>[];
                        final seenIds = <String>{};

                        for (final p in _userFirestorePosts) {
                          if (p.id.isNotEmpty && seenIds.add(p.id)) {
                            posts.add(
                              _liveProfile != null
                                  ? p.copyWith(
                                      username: _liveProfile!.name,
                                      userAvatarUrl:
                                          _liveProfile!.photoUrl.isNotEmpty
                                              ? _liveProfile!.photoUrl
                                              : p.userAvatarUrl,
                                    )
                                  : p,
                            );
                          }
                        }

                        for (final p in allRepoPosts) {
                          final matchesUid = _peerUid.isNotEmpty &&
                              p.ownerUid == _peerUid;
                          final matchesName = (p.ownerUid ?? '').isEmpty &&
                              p.username.trim().toLowerCase() ==
                                  username.trim().toLowerCase();
                          if ((matchesUid || matchesName) &&
                              seenIds.add(p.id)) {
                            posts.add(
                              _liveProfile != null
                                  ? p.copyWith(
                                      username: _liveProfile!.name,
                                      userAvatarUrl:
                                          _liveProfile!.photoUrl.isNotEmpty
                                              ? _liveProfile!.photoUrl
                                              : p.userAvatarUrl,
                                    )
                                  : p,
                            );
                          }
                        }

                        if (posts.isEmpty &&
                            fallbackImageUrl != null &&
                            fallbackImageUrl.isNotEmpty) {
                          posts.add(
                            PostItem(
                              id: '${username.toLowerCase()}_post_0',
                              ownerUid: _peerUid.isNotEmpty ? _peerUid : null,
                              username: username,
                              location: (data['subtitle'] ?? 'Seoul, South Korea')
                                  .toString(),
                              isVerified: data['isVerified'] ?? true,
                              userAvatarUrl: avatarUrl,
                              postImageUrl: fallbackImageUrl,
                              timeAgo: '24 jam yang lalu',
                              caption: (data['postQuote'] ??
                                      'A fresh slice of life. Menikmati setiap momen segar bersama Qcumber.')
                                  .toString(),
                              likeCount: 2540,
                            ),
                          );
                        }

                        if (posts.isEmpty) {
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.only(top: 140, bottom: 200),
                            child: Center(
                              child: Text(
                                'Tidak ada postingan',
                                style: GoogleFonts.poppins(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w400,
                                  color: subText,
                                  letterSpacing: 0.1,
                                ),
                              ),
                            ),
                          );
                        }

                        return ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(top: 16, bottom: 100),
                          itemCount: posts.length,
                          itemBuilder: (context, index) {
                            final post = posts[index];
                            return PostCard(
                              key: ValueKey(post.id),
                              post: post,
                              onProfileTap: () {},
                              onCommentTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        PostDetailPage(post: post),
                                  ),
                                );
                              },
                              onMenuTap: () =>
                                  showPostOptionsSheet(context, post),
                            );
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
      },
    );
  }
}
