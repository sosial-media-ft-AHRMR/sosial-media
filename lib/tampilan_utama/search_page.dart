import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../firebase/social_service.dart';
import '../mode_gelap_terang/theme_controller.dart';
import '../profil/profil.dart';
import '../screens/chat_room_screen.dart';
import '../theme/qcumber_colors.dart';
import '../widgets/user_avatar_image.dart';

/// Halaman Pencarian Qcumber
/// - Terhubung real-time dengan Cloud Firestore (`users`) sehingga bisa mencari teman asli
///   berdasarkan nama, @username, atau email, saling Follow, dan langsung buka Chat!
/// - Tetap menampilkan kreator contoh Figma agar hasil pencarian selalu kaya & familiar.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _searchController = TextEditingController();

  final List<Map<String, dynamic>> _sampleCreators = [
    {
      'username': 'Qcumber',
      'handle': '@qcumber',
      'subtitle': 'A fresh slice of life',
      'followers': '20RB',
      'following': '0',
      'avatarUrl': 'assets/feed/avatar_qcumber.jpg',
      'coverUrl': 'assets/feed/qcumber_cover.png',
      'bio': 'Lorem ipsum dolor sit amet, consectetur adipiscing elit.',
      'joinedDate': 'Bergabung April 2023',
      'postQuote': '',
      'postImageUrl': '',
      'isFollowing': false,
      'isRealUser': false,
    },
    {
      'username': 'Alexumber',
      'handle': '@acumber',
      'subtitle': 'New York, Amerika Serikat',
      'followers': '15RB',
      'following': '300',
      'avatarUrl': 'assets/feed/alexumber_avatar.jpg',
      'coverUrl': 'assets/feed/alexumber_cover.jpg',
      'bio': 'Lorem ipsum dolor sit amet, consectetur adipiscing elit.',
      'joinedDate': 'Bergabung April 2023',
      'postQuote': 'Lorem ipsum dolor sit amet, consectetur adipiscing elit.',
      'postImageUrl': 'assets/feed/alexumber_post1.jpg',
      'isFollowing': false,
      'isRealUser': false,
    },
    {
      'username': 'Your.Idol',
      'handle': '@your.idol',
      'subtitle': 'Music & Daily Life',
      'followers': '15RB',
      'following': '120',
      'avatarUrl': 'assets/feed/avatar_your_idol.png',
      'coverUrl': 'assets/feed/alexumber_cover.jpg',
      'bio': 'Music, daily life, and fresh acoustic moments 🎵',
      'joinedDate': 'Bergabung Januari 2023',
      'postQuote': 'Melodi terbaik tercipta saat hati merasa tenang dan bebas.',
      'postImageUrl': 'assets/feed/post_bali.png',
      'isFollowing': true,
      'isRealUser': false,
    },
    {
      'username': 'thv',
      'handle': '@thv',
      'subtitle': 'Seoul, South Korea',
      'followers': '128RB',
      'following': '15',
      'avatarUrl': 'assets/feed/avatar_thv.png',
      'coverUrl': 'assets/feed/alexumber_cover.jpg',
      'bio': 'Seoul vibes. Winter rain & city lights.',
      'joinedDate': 'Bergabung Desember 2022',
      'postQuote':
          'Rainy days in Seoul hit differently when looking outside the car window.',
      'postImageUrl': 'assets/feed/post_thv.png',
      'isFollowing': false,
      'isRealUser': false,
    },
    {
      'username': 'Shawn',
      'handle': '@shawn',
      'subtitle': 'Books & Coffee',
      'followers': '85RB',
      'following': '240',
      'avatarUrl': 'assets/feed/avatar_shawn.png',
      'coverUrl': 'assets/feed/alexumber_cover.jpg',
      'bio': 'Coffee enthusiast & book reader. Why We Sleep is a must-read.',
      'joinedDate': 'Bergabung Maret 2023',
      'postQuote':
          'A cup of dark roast and a good chapter before the day starts.',
      'postImageUrl': 'assets/feed/post_shawn.png',
      'isFollowing': false,
      'isRealUser': false,
    },
    {
      'username': 'Peter',
      'handle': '@peter',
      'subtitle': 'Film & Visual Arts',
      'followers': '42RB',
      'following': '95',
      'avatarUrl': 'assets/feed/avatar_peter.png',
      'coverUrl': 'assets/feed/alexumber_cover.jpg',
      'bio': 'Cinematography and film photography.',
      'joinedDate': 'Bergabung Februari 2023',
      'postQuote': 'Capture the shadows first; light will always find its way.',
      'postImageUrl': 'assets/feed/post_peter.png',
      'isFollowing': false,
      'isRealUser': false,
    },
    {
      'username': 'MrShadow',
      'handle': '@mrshadow',
      'subtitle': 'Amsterdam Street Life',
      'followers': '19RB',
      'following': '310',
      'avatarUrl': 'assets/feed/avatar_mrshadow.png',
      'coverUrl': 'assets/feed/alexumber_cover.jpg',
      'bio': 'Amsterdam canals, bicycles, and neon night photography.',
      'joinedDate': 'Bergabung Mei 2023',
      'postQuote': 'Night walks along Amsterdam canals never get old.',
      'postImageUrl': 'assets/feed/post_amsterdam.png',
      'isFollowing': false,
      'isRealUser': false,
    },
  ];

  List<AppUserProfile> _realUsers = [];
  Set<String> _followingIds = {};
  final Set<String> _pendingFollowUids = {};

  StreamSubscription<List<AppUserProfile>>? _usersSub;
  StreamSubscription<Set<String>>? _followingSub;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _subscribeFirestore();
  }

  void _subscribeFirestore() {
    try {
      _usersSub = SocialService.instance.streamAllUsers().listen(
        (users) {
          if (mounted) {
            setState(() => _realUsers = users);
          }
        },
        onError: (_) {},
      );

      final myUid = SocialService.instance.currentUid;
      if (myUid != null && myUid.isNotEmpty) {
        _followingSub = SocialService.instance.streamFollowingIds(myUid).listen(
          (ids) {
            if (mounted) {
              setState(() => _followingIds = ids);
            }
          },
          onError: (_) {},
        );
      }
    } catch (_) {
      // Firestore belum siap / offline: tetap tampilkan akun contoh
    }
  }

  @override
  void dispose() {
    _usersSub?.cancel();
    _followingSub?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {});
  }

  List<Map<String, dynamic>> _buildVisibleResults() {
    final query = _searchController.text.trim().toLowerCase();
    final myUid = SocialService.instance.currentUid;

    final realMapped = _realUsers
        .where((u) => query.isNotEmpty || u.uid != myUid)
        .map((u) => u.toCreatorMap(isFollowing: _followingIds.contains(u.uid)))
        .toList();

    if (query.isEmpty) {
      // Saat input kosong, tampilkan teman asli yang terdaftar agar mudah dicari & di-follow
      return realMapped;
    }

    bool matches(Map<String, dynamic> c) {
      final username = (c['username'] ?? '').toString().toLowerCase();
      final subtitle = (c['subtitle'] ?? '').toString().toLowerCase();
      final handle = (c['handle'] ?? '').toString().toLowerCase();
      final email = (c['email'] ?? '').toString().toLowerCase();
      return username.contains(query) ||
          subtitle.contains(query) ||
          handle.contains(query) ||
          email.contains(query);
    }

    return [
      ...realMapped.where(matches),
      ..._sampleCreators.where(matches),
    ];
  }

  void _openProfile(Map<String, dynamic> creator) {
    final myUid = SocialService.instance.currentUid;
    final targetUid = (creator['uid'] ?? '').toString();
    final isReal = creator['isRealUser'] == true;

    if ((isReal && myUid != null && targetUid == myUid) ||
        (!isReal && creator['username'] == 'Alexumber')) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const MyProfilePage(showBackButton: true),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) =>
              UserProfilePage(creatorData: creator, showBackButton: true),
        ),
      );
    }
  }

  Future<void> _handleToggleFollow(Map<String, dynamic> creator) async {
    final isReal = creator['isRealUser'] == true;
    final name = (creator['username'] ?? 'Pengguna').toString();

    if (!isReal) {
      final prev = creator['isFollowing'] == true;
      setState(() {
        creator['isFollowing'] = !prev;
      });
      _showSnack(prev
          ? 'Berhenti mengikuti $name'
          : 'Sekarang Anda mengikuti $name');
      return;
    }

    final myUid = SocialService.instance.currentUid;
    final targetUid = (creator['uid'] ?? '').toString();
    if (myUid == null || myUid.isEmpty) {
      _showSnack('Silakan login dulu untuk mengikuti teman.', isError: true);
      return;
    }
    if (targetUid == myUid || _pendingFollowUids.contains(targetUid)) return;

    setState(() => _pendingFollowUids.add(targetUid));
    try {
      final nowFollowing = await SocialService.instance.toggleFollow(
        myUid: myUid,
        targetUid: targetUid,
      );
      if (mounted) {
        _showSnack(nowFollowing
            ? 'Sekarang Anda mengikuti $name'
            : 'Berhenti mengikuti $name');
      }
    } catch (e) {
      if (mounted) {
        _showSnack('Gagal memperbarui status follow. Cek koneksi / aturan Firestore.', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _pendingFollowUids.remove(targetUid));
      }
    }
  }

  void _openChatWith(Map<String, dynamic> creator) {
    final myUid = SocialService.instance.currentUid;
    final targetUid = (creator['uid'] ?? '').toString();
    final isReal = creator['isRealUser'] == true &&
        myUid != null &&
        targetUid.isNotEmpty &&
        targetUid != myUid;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatRoomScreen(
          contactName: (creator['username'] ?? 'Teman').toString(),
          avatarAsset: (creator['avatarUrl'] ?? '').toString(),
          peerUid: isReal ? targetUid : null,
          peerUsername: (creator['handle'] ?? '').toString(),
        ),
      ),
    );
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: GoogleFonts.poppins(fontSize: 13, color: Colors.white),
        ),
        backgroundColor:
            isError ? Colors.red.shade700 : QcumberColors.primaryGreen,
        duration: const Duration(milliseconds: 1400),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeController.instance.isDarkMode;
    final primaryText = ThemeController.instance.primaryTextColor;
    final query = _searchController.text.trim();
    final results = _buildVisibleResults();

    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: isDark
            ? QcumberColors.darkModeGradient
            : QcumberColors.pageBackgroundGradient,
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),

            // 1. Judul "Pencarian"
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Text(
                'Pencarian',
                style: GoogleFonts.poppins(
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                  color: primaryText,
                  letterSpacing: -0.5,
                ),
              ),
            ),

            const SizedBox(height: 18),

            // 2. Kotak Input Pencarian
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF2D3326)
                      : const Color(0xFFF0F5EE),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark ? QcumberColors.lightSage : Colors.black,
                    width: 1.2,
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? Colors.white
                              : QcumberColors.primaryGreen,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Cari nama, @username, atau email...',
                          hintStyle: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: isDark
                                ? Colors.white54
                                : const Color(0xFF7A977A),
                          ),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    if (query.isNotEmpty)
                      GestureDetector(
                        onTap: () => _searchController.clear(),
                        child: Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Icon(
                            Icons.close_rounded,
                            color: isDark
                                ? Colors.white70
                                : QcumberColors.primaryGreen,
                            size: 20,
                          ),
                        ),
                      ),
                    Icon(
                      Icons.search_rounded,
                      color: isDark
                          ? QcumberColors.limeGreen
                          : QcumberColors.primaryGreen,
                      size: 26,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 18),

            if (query.isEmpty && results.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(
                  'Teman di Qcumber',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? QcumberColors.limeGreen
                        : QcumberColors.sageText,
                  ),
                ),
              ),

            // 3. Daftar Hasil Pencarian / Teman Terdaftar
            Expanded(
              child: results.isEmpty
                  ? (query.isEmpty
                      ? const SizedBox.shrink()
                      : Center(
                          child: Text(
                            'Akun "$query" tidak ditemukan',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: isDark
                                  ? Colors.white60
                                  : QcumberColors.sageText,
                            ),
                          ),
                        ))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
                      itemCount: results.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 16),
                      itemBuilder: (context, index) {
                        return _buildCreatorItem(results[index], isDark);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreatorItem(Map<String, dynamic> creator, bool isDark) {
    final myUid = SocialService.instance.currentUid;
    final targetUid = (creator['uid'] ?? '').toString();
    final isSelf = creator['isRealUser'] == true &&
        myUid != null &&
        targetUid == myUid;
    final bool isFollowing = creator['isFollowing'] == true;
    final bool isPending = _pendingFollowUids.contains(targetUid);
    final bool isReal = creator['isRealUser'] == true;
    final nameColor = isDark ? Colors.white : QcumberColors.primaryGreen;
    final subColor = isDark ? Colors.white70 : QcumberColors.sageText;

    return GestureDetector(
      onTap: () => _openProfile(creator),
      behavior: HitTestBehavior.opaque,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          UserAvatarImage(
            imageUrl: (creator['avatarUrl'] ?? '').toString(),
            size: 54,
            backgroundColor:
                isDark ? const Color(0xFF394631) : const Color(0xFFE2E8F0),
            iconColor: nameColor,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        (creator['username'] ?? 'Pengguna').toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: nameColor,
                        ),
                      ),
                    ),
                    if (isReal) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: QcumberColors.primaryGreen
                              .withValues(alpha: isDark ? 0.45 : 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isSelf ? 'Kamu' : 'Teman',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? QcumberColors.limeGreen
                                : QcumberColors.primaryGreen,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  (creator['subtitle'] ?? '').toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w400,
                    color: subColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${creator['followers']} Pengikut',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: isDark
                        ? QcumberColors.limeGreen
                        : QcumberColors.primaryGreen,
                  ),
                ),
              ],
            ),
          ),
          if (!isSelf) ...[
            if (isReal)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: InkWell(
                  onTap: () => _openChatWith(creator),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF394631)
                          : const Color(0xFFE2EDE0),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 18,
                      color: nameColor,
                    ),
                  ),
                ),
              ),
            GestureDetector(
              onTap: isPending ? null : () => _handleToggleFollow(creator),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: isFollowing
                      ? (isDark ? Colors.transparent : Colors.white)
                      : QcumberColors.primaryGreen,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isDark
                        ? QcumberColors.limeGreen
                        : QcumberColors.primaryGreen,
                    width: 1.5,
                  ),
                ),
                child: isPending
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: isFollowing
                              ? QcumberColors.primaryGreen
                              : Colors.white,
                        ),
                      )
                    : Text(
                        isFollowing ? 'Mengikuti' : 'Ikuti',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: isFollowing
                              ? (isDark
                                  ? QcumberColors.limeGreen
                                  : QcumberColors.primaryGreen)
                              : Colors.white,
                        ),
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
