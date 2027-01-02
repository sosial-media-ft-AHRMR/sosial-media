import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sosial_media/firebase/social_service.dart';
import 'package:sosial_media/mode_gelap_terang/theme_controller.dart';
import 'package:sosial_media/screens/chat_room_screen.dart';
import 'package:sosial_media/theme/qcumber_colors.dart';
import 'package:sosial_media/widgets/user_avatar_image.dart';

/// Model data untuk item percakapan di Chat List
class ChatItemData {
  final String id;
  final String name;
  final String lastMessage;
  final String time;
  final bool isAktif;
  final String avatarAsset;
  final String? peerUid;
  final String peerUsername;

  const ChatItemData({
    required this.id,
    required this.name,
    required this.lastMessage,
    required this.time,
    required this.isAktif,
    required this.avatarAsset,
    this.peerUid,
    this.peerUsername = '',
  });
}

class ChatListScreen extends StatefulWidget {
  final bool showBottomNav;

  const ChatListScreen({
    super.key,
    this.showBottomNav = true,
  });

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final TextEditingController _searchController = TextEditingController();
  int _currentBottomNavIndex = 3; // Index 3 adalah Pesan/Chat

  List<FirestoreChatSummary> _chatSummaries = [];
  Map<String, AppUserProfile> _userProfilesByUid = {};
  List<ChatItemData> _realChats = [];
  List<ChatItemData> _filteredChats = [];
  StreamSubscription<List<FirestoreChatSummary>>? _chatsSub;
  StreamSubscription<List<AppUserProfile>>? _usersSub;
  Timer? _presenceRefreshTimer;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _subscribeRealChats();
    _presenceRefreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (mounted) _rebuildChats();
      },
    );
  }

  void _subscribeRealChats() {
    final myUid = SocialService.instance.currentUid;
    if (myUid == null || myUid.isEmpty) return;
    try {
      _chatsSub = SocialService.instance.streamUserChats(myUid).listen(
        (summaries) {
          if (!mounted) return;
          _chatSummaries = summaries;
          _rebuildChats();
        },
        onError: (_) {},
      );
      _usersSub = SocialService.instance.streamAllUsers().listen(
        (users) {
          if (!mounted) return;
          _userProfilesByUid = {for (final u in users) u.uid: u};
          _rebuildChats();
        },
        onError: (_) {},
      );
    } catch (_) {}
  }

  void _rebuildChats() {
    final myUid = SocialService.instance.currentUid;
    final myShowStatus =
        (myUid != null && _userProfilesByUid[myUid] != null)
            ? _userProfilesByUid[myUid]!.showActivityStatus
            : true;

    _realChats = _chatSummaries.map((s) {
      final peerProfile = _userProfilesByUid[s.peerUid];
      final isPeerActive =
          myShowStatus && (peerProfile?.isEffectivelyOnline ?? false);
      final resolvedName =
          (peerProfile != null && peerProfile.name.trim().isNotEmpty)
              ? peerProfile.name
              : s.peerName;
      final resolvedAvatar =
          (peerProfile != null && peerProfile.photoUrl.trim().isNotEmpty)
              ? peerProfile.photoUrl
              : s.peerPhotoUrl;
      final resolvedUsername =
          (peerProfile != null && peerProfile.username.trim().isNotEmpty)
              ? peerProfile.username
              : s.peerUsername;

      return ChatItemData(
        id: s.chatId,
        name: resolvedName,
        lastMessage: s.lastMessage,
        time: s.formattedTime,
        isAktif: isPeerActive,
        avatarAsset: resolvedAvatar,
        peerUid: s.peerUid,
        peerUsername: resolvedUsername,
      );
    }).toList();
    _applyFilter();
  }

  @override
  void dispose() {
    _presenceRefreshTimer?.cancel();
    _chatsSub?.cancel();
    _usersSub?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _applyFilter();
  }

  void _applyFilter() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredChats = List<ChatItemData>.from(_realChats);
      } else {
        _filteredChats = _realChats.where((chat) {
          return chat.name.toLowerCase().contains(query) ||
              chat.peerUsername.toLowerCase().contains(query) ||
              chat.lastMessage.toLowerCase().contains(query);
        }).toList();
      }
    });
  }

  void _openChatRoom(ChatItemData chat) {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => ChatRoomScreen(
          contactName: chat.name,
          avatarAsset: chat.avatarAsset,
          peerUid: chat.peerUid,
          peerUsername: chat.peerUsername,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(1, 0),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            )),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeController.instance,
      builder: (context, _) {
        final isDark = ThemeController.instance.isDarkMode;
        final primaryText = ThemeController.instance.primaryTextColor;
        return Scaffold(
      backgroundColor: isDark ? const Color(0xFF25281E) : Colors.white,
      body: Container(
        decoration: BoxDecoration(
          gradient: isDark
              ? QcumberColors.darkModeGradient
              : const RadialGradient(
                  center: Alignment(0.85, -0.65),
                  radius: 1.35,
                  colors: [
                    Color(0xFFA5C895), // Gradasi hijau pastel lembut khas Figma
                    Color(0xFFFFFFFF), // Memudar ke putih bersih
                  ],
                ),
        ),
        child: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),

                  // 1. App Bar Header: Judul Aplikasi "Qcumber"
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      'Qcumber',
                      style: TextStyle(
                        fontFamily: 'sans-serif',
                        fontSize: 36,
                        fontWeight: FontWeight.w700,
                        color: primaryText,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 2. Search Bar: Input pencarian dengan background & icon khas Figma
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF181E15)
                            : const Color(0xFFE9F1E4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF82A86C)
                              : const Color(0xFF165540),
                          width: 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              style: TextStyle(
                                fontSize: 16,
                                color: primaryText,
                                fontWeight: FontWeight.w500,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Search...',
                                hintStyle: TextStyle(
                                  fontSize: 16,
                                  color: ThemeController.instance.secondaryTextColor,
                                  fontWeight: FontWeight.w400,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                          if (_searchController.text.isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                _searchController.clear();
                              },
                              child: Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Icon(
                                  Icons.close,
                                  size: 20,
                                  color: ThemeController.instance.secondaryTextColor,
                                ),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.only(right: 14),
                            child: Icon(
                              Icons.search,
                              size: 26,
                              color: primaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  // 3. Section Title: "Pesan"
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      'Pesan',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: primaryText,
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // 4. Daftar Percakapan (ListView Chat Items)
                  Expanded(
                    child: _filteredChats.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _searchController.text.trim().isEmpty
                                      ? Icons.chat_bubble_outline_rounded
                                      : Icons.search_off,
                                  size: 48,
                                  color: primaryText.withValues(alpha: 0.45),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _searchController.text.trim().isEmpty
                                      ? 'Belum ada percakapan.\nCari teman di tab Pencarian untuk mulai chat.'
                                      : 'Pesan tidak ditemukan',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 15,
                                    color: primaryText.withValues(alpha: 0.7),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            padding: EdgeInsets.only(
                              top: 8,
                              bottom: widget.showBottomNav ? 110 : 90,
                            ),
                            itemCount: _filteredChats.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 4),
                            itemBuilder: (context, index) {
                              final chat = _filteredChats[index];
                              return _buildChatItem(chat);
                            },
                          ),
                  ),
                ],
              ),

              // 5. Floating Bottom Navigation Bar (Hanya tampil jika showBottomNav = true)
              if (widget.showBottomNav)
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 24,
                  child: _buildFloatingBottomNav(),
                ),
            ],
          ),
        ),
      ),
    );
      },
    );
  }

  /// Widget Item Percakapan
  Widget _buildChatItem(ChatItemData chat) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openChatRoom(chat),
        splashColor: const Color(0xFF165540).withValues(alpha: 0.08),
        highlightColor: const Color(0xFF165540).withValues(alpha: 0.04),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Row(
            children: [
              // Avatar Bulat Bersih & Badge Status Online/Aktif Sesuai Figma
              Stack(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: UserAvatarImage(
                      imageUrl: chat.avatarAsset,
                      size: 58,
                      backgroundColor: ThemeController.instance.isDarkMode
                          ? const Color(0xFF232C1F)
                          : const Color(0xFFD8E4D5),
                      iconColor: ThemeController.instance.primaryTextColor,
                      iconSize: 32,
                    ),
                  ),

                  // Titik hijau hanya tampil saat akun sedang aktif
                  if (chat.isAktif)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF165540),
                          border: Border.all(
                            color: ThemeController.instance.isDarkMode
                                ? const Color(0xFF181E15)
                                : Colors.white,
                            width: 2.2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),

              const SizedBox(width: 16),

              // Info Nama & Pesan Terakhir
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chat.name,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: ThemeController.instance.primaryTextColor,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _buildLastMessageSubtitle(chat),
                  ],
                ),
              ),

              // Waktu Pesan
              Text(
                chat.time,
                style: TextStyle(
                  fontSize: 14,
                  color: ThemeController.instance.primaryTextColor,
                  fontWeight: FontWeight.w300,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLastMessageSubtitle(ChatItemData chat) {
    final secondaryColor = ThemeController.instance.secondaryTextColor;
    final statusText = chat.isAktif ? 'Aktif' : 'Tidak Aktif';
    final rawLast = chat.lastMessage.trim();
    final isVoiceNote = rawLast == 'Pesan suara' ||
        rawLast.startsWith('Pesan suara (') ||
        (rawLast.startsWith('🎤') && rawLast.contains('Pesan suara'));
    final isVideoCall = rawLast == 'Panggilan video' ||
        (rawLast.startsWith('📹') && rawLast.contains('Panggilan video'));
    final isAudioCall = rawLast == 'Panggilan suara' ||
        (rawLast.startsWith('📞') && rawLast.contains('Panggilan suara'));

    IconData? leadingIcon;
    String displayLast = rawLast;
    if (isVoiceNote) {
      leadingIcon = Icons.mic_none_rounded;
      displayLast = rawLast.replaceFirst(RegExp(r'^🎤\s*'), '');
    } else if (isVideoCall) {
      leadingIcon = Icons.videocam_outlined;
      displayLast = rawLast.replaceFirst(RegExp(r'^📹\s*'), '');
    } else if (isAudioCall) {
      leadingIcon = Icons.call_outlined;
      displayLast = rawLast.replaceFirst(RegExp(r'^📞\s*'), '');
    }

    if (leadingIcon != null) {
      return Row(
        children: [
          Icon(
            leadingIcon,
            size: 16,
            color: secondaryColor,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              '$displayLast  •  $statusText',
              style: TextStyle(
                fontSize: 14,
                color: secondaryColor,
                fontWeight: FontWeight.w400,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    }

    return Text(
      rawLast.isNotEmpty ? '$rawLast  •  $statusText' : statusText,
      style: TextStyle(
        fontSize: 14,
        color: secondaryColor,
        fontWeight: FontWeight.w400,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  /// Widget Floating Bottom Navigation Bar
  Widget _buildFloatingBottomNav() {
    final isDark = ThemeController.instance.isDarkMode;
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF25281E) : Colors.white,
        borderRadius: BorderRadius.circular(35),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.09),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildNavIconButton(
            index: 0,
            icon: Icons.home_outlined,
            activeIcon: Icons.home,
          ),
          _buildNavIconButton(
            index: 1,
            icon: Icons.search,
            activeIcon: Icons.search,
          ),
          // Center Add Button (+)
          GestureDetector(
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Buat Postingan Baru'),
                  duration: Duration(seconds: 1),
                ),
              );
            },
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFF2B7853),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF2B7853).withValues(alpha: 0.35),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.add,
                color: Colors.white,
                size: 26,
              ),
            ),
          ),
          _buildNavIconButton(
            index: 3,
            icon: Icons.chat_bubble_outline_rounded,
            activeIcon: Icons.chat_bubble_rounded,
          ),
          _buildNavIconButton(
            index: 4,
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildNavIconButton({
    required int index,
    required IconData icon,
    required IconData activeIcon,
  }) {
    final bool isActive = _currentBottomNavIndex == index;
    return GestureDetector(
      onTap: () {
        setState(() {
          _currentBottomNavIndex = index;
        });
      },
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isActive
              ? const Color(0xFF2B7853).withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          isActive ? activeIcon : icon,
          size: 26,
          color: isActive
              ? const Color(0xFF2B7853)
              : const Color(0xFF7E8E85),
        ),
      ),
    );
  }
}
