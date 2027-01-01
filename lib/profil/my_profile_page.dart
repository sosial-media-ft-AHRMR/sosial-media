import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/post_item.dart';
import '../models/story_item.dart';
import '../mode_gelap_terang/theme_controller.dart';
import '../pembuatan_feed/post_detail_page.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../theme/qcumber_colors.dart';
import '../widgets/popups/post_options_sheet.dart';
import '../widgets/popups/share_bottom_sheet.dart';
import '../widgets/post_card.dart';
import 'edit_profil_page.dart';

/// Halaman Profil Pribadi (My Profile) Sesuai 99% dengan Desain Figma My Profile.png
/// - Banner Cover Arsitektur hitam-putih Park Ave
/// - Sudut lengkung lembut di kanan dan kiri atas kartu profil
/// - Avatar bulat dengan border putih tebal di kiri atas
/// - Nama "Alexumber" & Handle "@acumber"
/// - Bio "Lorem ipsum dolor sit amet, consectetur adipiscing elit."
/// - Statistik "15RB Pengikut  300 Diikuti"
/// - Tombol "Edit Profil" (menavigasi ke EditProfilePage dan memperbarui data secara dinamis)
/// - Tombol "Bagikan Profil"
/// - Feed postingan berlekuk (NotchedPhotoClipper) dengan pemandangan arsitektur
class MyProfilePage extends StatefulWidget {
  final bool showBackButton;

  const MyProfilePage({
    super.key,
    this.showBackButton = false,
  });

  @override
  State<MyProfilePage> createState() => _MyProfilePageState();
}

class _MyProfilePageState extends State<MyProfilePage> {
  String _name = 'Pengguna Qcumber';
  String _handle = '@pengguna';
  String _bio = 'Belum ada bio.';
  String _avatarUrl = '';
  String _coverUrl = '';
  String _followers = '0';
  String _following = '0';
  bool _isLoggedInUser = false;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileSub;

  late List<PostItem> _myPosts;

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
    _initializePosts();
  }

  @override
  void dispose() {
    _profileSub?.cancel();
    super.dispose();
  }

  Future<void> _loadUserProfile() async {
    final user = AuthService.instance.currentUser;
    if (user != null) {
      _isLoggedInUser = true;
      _followers = '0';
      _following = '0';
      _avatarUrl = (user.photoURL != null && user.photoURL!.isNotEmpty)
          ? user.photoURL!
          : '';
      _coverUrl = '';
      if (user.displayName != null && user.displayName!.isNotEmpty) {
        _name = user.displayName!;
      }
      if (user.email != null && user.email!.isNotEmpty) {
        _handle = '@${user.email!.split('@').first}';
      }

      final profile = await AuthService.instance.getUserProfile(user.uid);
      if (profile != null && mounted) {
        _applyProfileData(profile);
      } else if (mounted) {
        setState(_initializePosts);
      }

      // Pantau perubahan jumlah pengikut / diikuti secara real-time
      _profileSub?.cancel();
      _profileSub = AuthService.instance.getUserProfileStream(user.uid).listen(
        (doc) {
          final data = doc.data();
          if (data != null && mounted) {
            _applyProfileData(data);
          }
        },
        onError: (_) {},
      );
    }
  }

  void _applyProfileData(Map<String, dynamic> profile) {
    final prevName = _name;
    setState(() {
      if (profile['name'] != null && profile['name'].toString().isNotEmpty) {
        _name = profile['name'];
      }
      if (profile['username'] != null &&
          profile['username'].toString().isNotEmpty) {
        _handle = profile['username'];
      }
      if (profile['bio'] != null && profile['bio'].toString().isNotEmpty) {
        _bio = profile['bio'];
      }
      if (profile['photoUrl'] != null &&
          profile['photoUrl'].toString().isNotEmpty) {
        _avatarUrl = profile['photoUrl'];
      }
      if (profile['coverUrl'] != null &&
          profile['coverUrl'].toString().isNotEmpty) {
        _coverUrl = profile['coverUrl'];
      }
      if (profile['followersCount'] != null) {
        _followers = profile['followersCount'].toString();
      }
      if (profile['followingCount'] != null) {
        _following = profile['followingCount'].toString();
      }
      _initializePosts();
    });

    final user = AuthService.instance.currentUser;
    ApiService.currentUserName = _name;
    ApiService.currentUsername = _handle;
    if (_avatarUrl.isNotEmpty) {
      ApiService.currentUserPhotoUrl = _avatarUrl;
    }
    PostRepository.updateAuthorInfo(
      ownerUid: user?.uid,
      oldName: prevName,
      newName: _name,
      newAvatarUrl: _avatarUrl,
    );
    StoryRepository.updateAuthorInfo(
      ownerUid: user?.uid,
      oldName: prevName,
      newName: _name,
      newAvatarUrl: _avatarUrl,
    );
    if (user != null && (_name.isNotEmpty || _avatarUrl.isNotEmpty)) {
      unawaited(
        AuthService.instance.syncAuthorContentInFirestore(
          uid: user.uid,
          name: _name,
          photoUrl: _avatarUrl,
        ),
      );
    }
  }

  void _initializePosts() {
    _myPosts = [];
  }

  Future<void> _openEditProfile() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (context) => EditProfilePage(
          initialName: _name,
          initialUsername: _handle,
          initialBio: _bio,
          avatarUrl: _avatarUrl,
          coverUrl: _coverUrl,
        ),
      ),
    );

    if (result != null && mounted) {
      final oldName = _name;
      setState(() {
        if (result['name'] != null && result['name'].toString().isNotEmpty) {
          _name = result['name'].toString().trim();
        }
        if (result['handle'] != null &&
            result['handle'].toString().isNotEmpty) {
          final rawHandle = result['handle'].toString().trim();
          _handle = rawHandle.startsWith('@') ? rawHandle : '@$rawHandle';
        }
        if (result['bio'] != null) {
          _bio = result['bio'].toString().trim();
        }
        if (result['avatarUrl'] != null &&
            result['avatarUrl'].toString().isNotEmpty) {
          _avatarUrl = result['avatarUrl'].toString();
        }
        if (result['coverUrl'] != null &&
            result['coverUrl'].toString().isNotEmpty) {
          _coverUrl = result['coverUrl'].toString();
        }
        _initializePosts();
      });

      final user = AuthService.instance.currentUser;
      ApiService.currentUserName = _name;
      ApiService.currentUsername = _handle;
      ApiService.currentUserPhotoUrl = _avatarUrl;
      PostRepository.updateAuthorInfo(
        ownerUid: user?.uid,
        oldName: oldName,
        newName: _name,
        newAvatarUrl: _avatarUrl,
      );
      StoryRepository.updateAuthorInfo(
        ownerUid: user?.uid,
        oldName: oldName,
        newName: _name,
        newAvatarUrl: _avatarUrl,
      );

      if (user != null) {
        await AuthService.instance.updateUserProfile(
          uid: user.uid,
          name: _name,
          username: _handle,
          bio: _bio,
          photoUrl: _avatarUrl,
          coverUrl: _coverUrl,
        );
      }
    }
  }

  void _shareProfile() {
    showShareBottomSheet(
      context,
      title: 'Bagikan profil $_handle',
      postAuthor: _handle,
      postUrl: 'https://qcumber.app/$_handle',
      isProfile: true,
    );
  }

  Widget _buildProfileImage(String path, {required Widget fallback}) {
    if (path.trim().isEmpty) {
      return fallback;
    }
    if (path.startsWith('data:image/')) {
      try {
        final commaIdx = path.indexOf(',');
        final b64 = commaIdx >= 0 ? path.substring(commaIdx + 1) : path;
        return Image.memory(
          base64Decode(b64),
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
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    }
    if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    }
    return Image.file(
      File(path),
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => fallback,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeController.instance,
      builder: (context, _) {
        final isDark = ThemeController.instance.isDarkMode;
        return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: isDark
              ? QcumberColors.darkModeGradient
              : QcumberColors.pageBackgroundGradient,
        ),
        child: RefreshIndicator(
          color: const Color(0xFF165540),
          onRefresh: () async {
            await Future.wait([
              _loadUserProfile(),
              PostRepository.loadFromApi(),
            ]);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Cover Banner & Header Stack (Sesuai My Profile.png)
              SizedBox(
                height: 240,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Gambar Sampul Arsitektur Park Ave / Foto Sampul User
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: 185,
                      child: _buildProfileImage(
                        _coverUrl,
                        fallback: Container(
                          decoration: const BoxDecoration(
                            gradient: QcumberColors.midGreenGradient,
                          ),
                        ),
                      ),
                    ),

                    // Tombol Kembali (<) Jika halaman dibuka secara push route
                    if (widget.showBackButton)
                      Positioned(
                        top: MediaQuery.of(context).padding.top + 8,
                        left: 18,
                        child: GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: const Color(0xFFC7E39F).withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.1),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.chevron_left_rounded,
                                color: Color(0xFF165540),
                                size: 30,
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Kontainer Lengkung Mulai di Y = 168 (menyatu mulus tanpa garis putih)
                    Positioned(
                      top: 168,
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF141B11)
                              : const Color(0xFFE5EFE2),
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(32),
                            topRight: Radius.circular(32),
                          ),
                        ),
                      ),
                    ),

                    // Avatar Bulat Berborder Hijau Sage Lembut (#D8E8D1) di Kiri Bawah Cover
                    Positioned(
                      top: 115,
                      left: 20,
                      child: Container(
                        width: 104,
                        height: 104,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF82A86C)
                                : const Color(0xFFD8E8D1),
                            width: 4,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: _buildProfileImage(
                            _avatarUrl,
                            fallback: Container(
                              color: isDark
                                  ? const Color(0xFF232C1F)
                                  : const Color(0xFFDEEBCE),
                              child: Icon(
                                Icons.person,
                                size: 54,
                                color: isDark
                                    ? ThemeController.instance.primaryTextColor
                                    : const Color(0xFF165540),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Nama Akun "Alexumber" dan Handle "@acumber" di Kanan Avatar
                    Positioned(
                      top: 178,
                      left: 138,
                      right: 20,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _name,
                            style: GoogleFonts.poppins(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: ThemeController.instance.primaryTextColor,
                              height: 1.1,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _handle,
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w400,
                              color: ThemeController.instance.secondaryTextColor,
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

              // 2. Bagian Konten Profil di Bawah Banner (warna menyatu mulus)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF141B11)
                      : const Color(0xFFE5EFE2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 16),

                    // Bio Profil (Sesuai My Profile.png)
                    Text(
                      _bio,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: ThemeController.instance.secondaryTextColor,
                        height: 1.4,
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Statistik Pengikut & Diikuti (15RB Pengikut  300 Diikuti)
                    RichText(
                      text: TextSpan(
                        style: GoogleFonts.poppins(
                          color: ThemeController.instance.primaryTextColor,
                          fontSize: 14,
                        ),
                        children: [
                          TextSpan(
                            text: _followers,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const TextSpan(
                            text: ' Pengikut    ',
                            style: TextStyle(fontWeight: FontWeight.w400),
                          ),
                          TextSpan(
                            text: _following,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const TextSpan(
                            text: ' Diikuti',
                            style: TextStyle(fontWeight: FontWeight.w400),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Baris Dua Tombol Aksi: "Edit Profil" & "Bagikan Profil"
                    Row(
                      children: [
                        // Tombol Edit Profil
                        Expanded(
                          child: GestureDetector(
                            onTap: _openEditProfile,
                            child: Container(
                              height: 38,
                              decoration: BoxDecoration(
                                color: Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: ThemeController.instance.primaryTextColor,
                                  width: 1.5,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  'Edit Profil',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: ThemeController.instance.primaryTextColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(width: 12),

                        // Tombol Bagikan Profil
                        Expanded(
                          child: GestureDetector(
                            onTap: _shareProfile,
                            child: Container(
                              height: 38,
                              decoration: BoxDecoration(
                                color: Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: ThemeController.instance.primaryTextColor,
                                  width: 1.5,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  'Bagikan Profil',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: ThemeController.instance.primaryTextColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),
                  ],
                ),
              ),

              // 3. Feed Postingan Notched Foto (sinkron dengan PostRepository)
              ValueListenableBuilder<List<PostItem>>(
                valueListenable: PostRepository.postsNotifier,
                builder: (context, allPosts, _) {
                  final currentUid = AuthService.instance.currentUser?.uid;
                  final displayPosts = _isLoggedInUser
                      ? allPosts.where((p) {
                          if (currentUid != null && p.ownerUid == currentUid) {
                            return true;
                          }
                          return (p.ownerUid ?? '').isEmpty &&
                              p.username.toLowerCase() == _name.toLowerCase();
                        }).toList()
                      : _myPosts;

                  if (displayPosts.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(24, 48, 24, 140),
                      child: Center(
                        child: Column(
                          children: [
                            Icon(
                              Icons.photo_library_outlined,
                              size: 52,
                              color: isDark
                                  ? const Color(0xFFC7E39F)
                                  : const Color(0xFF82A86C),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Belum ada postingan',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color:
                                    ThemeController.instance.primaryTextColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tekan tombol + di bawah untuk membagikan momen pertamamu.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: ThemeController.instance.secondaryTextColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(top: 8, bottom: 120),
                    itemCount: displayPosts.length,
                    itemBuilder: (context, index) {
                      final post = displayPosts[index];
                      return PostCard(
                        key: ValueKey(post.id),
                        post: post,
                        onProfileTap: () {},
                        onCommentTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => PostDetailPage(post: post),
                            ),
                          );
                        },
                        onMenuTap: () => showPostOptionsSheet(context, post),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
        ),
      ),
        );
      },
    );
  }
}

