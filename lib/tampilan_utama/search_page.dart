import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../firebase/social_service.dart';
import '../mode_gelap_terang/theme_controller.dart';
import '../profil/profil.dart';
import '../screens/chat_room_screen.dart';
import '../services/api_service.dart';
import '../theme/qcumber_colors.dart';
import '../widgets/user_avatar_image.dart';

/// Halaman Pencarian Qcumber
/// - Terhubung real-time dengan Cloud Firestore (`users`) sehingga bisa mencari teman asli
///   berdasarkan nama atau @username, saling Follow, dan langsung buka Chat!
/// - Tetap menampilkan kreator contoh Figma agar hasil pencarian selalu kaya & familiar.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _searchController = TextEditingController();

  static const Set<String> _seedUids = {
    'uid_thv',
    'uid_shawn',
    'uid_your_idol',
    'uid_peter',
    'uid_mrshadow',
    'uid_alexumber',
  };

  List<AppUserProfile> _realUsers = [];
  List<AppUserProfile> _apiUsers = [];
  Set<String> _followingIds = {};
  final Set<String> _pendingFollowUids = {};
  String? _firestoreWarning;

  static final Map<String, List<Map<String, dynamic>>> _sessionHistoryCache =
      {};
  List<Map<String, dynamic>> _searchHistory = [];

  StreamSubscription<List<AppUserProfile>>? _usersSub;
  StreamSubscription<Set<String>>? _followingSub;

  String? get _safeMyUid {
    try {
      return SocialService.instance.currentUid;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _loadSearchHistory();
    _subscribeFirestore();
    _loadApiUsers();
  }

  Future<void> _loadSearchHistory() async {
    final uid = _safeMyUid;
    final cacheKey = (uid != null && uid.isNotEmpty) ? uid : '_guest';
    final cached = _sessionHistoryCache[cacheKey];
    if (cached != null) {
      _searchHistory = List<Map<String, dynamic>>.from(cached);
    }
    if (uid == null || uid.isEmpty) return;

    final remote = await SocialService.instance.fetchSearchHistory(uid);
    if (!mounted) return;
    if (remote.isNotEmpty || _searchHistory.isEmpty) {
      setState(() {
        _searchHistory = remote;
        _sessionHistoryCache[cacheKey] =
            List<Map<String, dynamic>>.from(remote);
      });
    }
  }

  String _historyEntryKey(Map<String, dynamic> entry) {
    final uid = (entry['uid'] ?? '').toString().trim();
    if (uid.isNotEmpty) return 'uid:$uid';
    final handle = (entry['handle'] ?? '').toString().trim().toLowerCase();
    final name = (entry['username'] ?? '').toString().trim().toLowerCase();
    return 'name:$handle|$name';
  }

  Map<String, dynamic> _toCompactHistoryEntry(Map<String, dynamic> creator) {
    final avatar = (creator['avatarUrl'] ?? '').toString();
    return <String, dynamic>{
      'uid': (creator['uid'] ?? '').toString(),
      'username': (creator['username'] ?? 'Pengguna').toString(),
      'handle': (creator['handle'] ?? '').toString(),
      'subtitle': (creator['subtitle'] ?? '').toString(),
      'email': (creator['email'] ?? '').toString(),
      'followers': (creator['followers'] ?? '0').toString(),
      'isRealUser': creator['isRealUser'] == true,
      'isVerified': creator['isVerified'] == true,
      if (!avatar.startsWith('data:image/')) 'avatarUrl': avatar,
    };
  }

  void _persistSearchHistory() {
    final uid = _safeMyUid;
    final cacheKey = (uid != null && uid.isNotEmpty) ? uid : '_guest';
    _sessionHistoryCache[cacheKey] =
        List<Map<String, dynamic>>.from(_searchHistory);
    if (uid != null && uid.isNotEmpty) {
      unawaited(SocialService.instance.saveSearchHistory(uid, _searchHistory));
    }
  }

  void _recordSearchHistory(Map<String, dynamic> creator) {
    final compact = _toCompactHistoryEntry(creator);
    final key = _historyEntryKey(compact);
    final updated = List<Map<String, dynamic>>.from(_searchHistory)
      ..removeWhere((item) => _historyEntryKey(item) == key)
      ..insert(0, compact);
    if (updated.length > 15) {
      updated.removeRange(15, updated.length);
    }
    setState(() => _searchHistory = updated);
    _persistSearchHistory();
  }

  void _removeSearchHistoryItem(Map<String, dynamic> entry) {
    final key = _historyEntryKey(entry);
    setState(() {
      _searchHistory = List<Map<String, dynamic>>.from(_searchHistory)
        ..removeWhere((item) => _historyEntryKey(item) == key);
    });
    _persistSearchHistory();
  }

  void _clearAllSearchHistory() {
    setState(() => _searchHistory = []);
    _persistSearchHistory();
  }

  Future<void> _loadApiUsers() async {
    final rows = await ApiService.fetchUsers();
    if (!mounted || rows == null) return;
    final parsed = rows
        .map((row) => AppUserProfile.fromMap((row['uid'] ?? '').toString(), row))
        .where((u) => u.uid.isNotEmpty && !_seedUids.contains(u.uid))
        .toList();
    setState(() {
      _apiUsers = parsed;
    });
  }

  Future<void> _refreshAllUsers() async {
    await Future.wait([
      SocialService.instance.syncAllUsersToApi(),
      _loadApiUsers(),
    ]);
    if (mounted && SocialService.instance.lastFirestoreError != null) {
      final err = SocialService.instance.lastFirestoreError!;
      if (err.contains('permission-denied')) {
        setState(() {
          _firestoreWarning =
              'Akses daftar teman Firestore ditolak (permission-denied). Pastikan Rules di Firebase Console sudah memakai isi file firestore.rules.';
        });
      }
    }
  }

  void _subscribeFirestore() {
    try {
      _usersSub = SocialService.instance.streamAllUsers().listen(
        (users) {
          if (mounted) {
            setState(() {
              _realUsers = users;
              _firestoreWarning = null;
            });
          }
        },
        onError: (e) {
          final msg = e.toString();
          debugPrint('SearchPage streamAllUsers error: $msg');
          if (mounted && msg.contains('permission-denied')) {
            setState(() {
              _firestoreWarning =
                  'Akses daftar teman Firestore ditolak (permission-denied). Publikasikan firestore.rules di Firebase Console agar semua akun teman bisa dicari & masuk Web Admin.';
            });
          }
        },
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
      // Firestore belum siap / offline: tetap tampilkan akun dari MySQL / contoh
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

  Map<String, AppUserProfile> _buildMergedUserMap() {
    final mergedByUid = <String, AppUserProfile>{};
    for (final u in _apiUsers) {
      mergedByUid[u.uid] = u;
    }
    for (final u in _realUsers) {
      mergedByUid[u.uid] = u;
    }
    return mergedByUid;
  }

  List<Map<String, dynamic>> _buildVisibleResults() {
    final query = _searchController.text.trim().toLowerCase();
    final myUid = _safeMyUid;
    final mergedByUid = _buildMergedUserMap();

    final mergedList = mergedByUid.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    final realMapped = mergedList
        .where((u) => query.isNotEmpty || u.uid != myUid)
        .map((u) => u.toCreatorMap(isFollowing: _followingIds.contains(u.uid)))
        .toList();

    if (query.isEmpty) {
      // Jangan tampilkan daftar semua pengguna sebelum pengguna mengetik kata kunci
      return const [];
    }

    bool matches(Map<String, dynamic> c) {
      final name = (c['username'] ?? '').toString().toLowerCase();
      final handle = (c['handle'] ?? '').toString().toLowerCase();
      final normalizedHandle =
          handle.startsWith('@') ? handle.substring(1) : handle;
      if (query.startsWith('@')) {
        final handleQuery = query.substring(1);
        return handleQuery.isNotEmpty && normalizedHandle.contains(handleQuery);
      }
      return name.contains(query) || normalizedHandle.contains(query);
    }

    return realMapped.where(matches).toList();
  }

  List<Map<String, dynamic>> _resolveHistoryEntries() {
    if (_searchHistory.isEmpty) return const [];
    final mergedByUid = _buildMergedUserMap();
    return _searchHistory.map((item) {
      final uid = (item['uid'] ?? '').toString().trim();
      final live = uid.isNotEmpty ? mergedByUid[uid] : null;
      if (live != null) {
        return live.toCreatorMap(isFollowing: _followingIds.contains(uid));
      }
      return item;
    }).toList();
  }

  void _openProfile(Map<String, dynamic> creator) {
    _recordSearchHistory(creator);
    final myUid = _safeMyUid;
    final targetUid = (creator['uid'] ?? '').toString();
    final isReal = creator['isRealUser'] == true;

    if (isReal && myUid != null && targetUid == myUid) {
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
    if (_searchController.text.trim().isNotEmpty) {
      _recordSearchHistory(creator);
    }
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
    _recordSearchHistory(creator);
    final myUid = _safeMyUid;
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
    return ListenableBuilder(
      listenable: ThemeController.instance,
      builder: (context, _) {
        final isDark = ThemeController.instance.isDarkMode;
        final primaryText = ThemeController.instance.primaryTextColor;
        final query = _searchController.text.trim();
        final results = _buildVisibleResults();
        final historyEntries =
            query.isEmpty ? _resolveHistoryEntries() : const <Map<String, dynamic>>[];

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

            // 2. Kotak Input Pencarian dengan Border Tipis & Ikon Kaca Pembesar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF181E15) : const Color(0xFFF0F5EE),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark ? const Color(0xFF82A86C) : Colors.black,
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
                          color: ThemeController.instance.primaryTextColor,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Cari nama atau @username...',
                          hintStyle: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: isDark
                                ? const Color(0xFF8FB57A)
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
                            color: ThemeController.instance.secondaryTextColor,
                            size: 20,
                          ),
                        ),
                      ),
                    Icon(
                      Icons.search_rounded,
                      color: ThemeController.instance.primaryTextColor,
                      size: 26,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 18),

            if (_firestoreWarning != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF3A2914)
                        : const Color(0xFFFFF4E5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFFE0A96D)
                          : const Color(0xFFD97706),
                    ),
                  ),
                  child: Text(
                    _firestoreWarning!,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: isDark
                          ? const Color(0xFFFFDFB0)
                          : const Color(0xFF92400E),
                      height: 1.35,
                    ),
                  ),
                ),
              ),

            if (query.isEmpty && historyEntries.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Riwayat Pencarian',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? QcumberColors.limeGreen
                            : QcumberColors.sageText,
                      ),
                    ),
                    GestureDetector(
                      onTap: _clearAllSearchHistory,
                      child: Text(
                        'Hapus semua',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? QcumberColors.limeGreen
                              : QcumberColors.primaryGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // 3. Riwayat Pencarian (saat kosong) / Daftar Hasil Pencarian (saat mengetik)
            Expanded(
              child: RefreshIndicator(
                color: QcumberColors.primaryGreen,
                onRefresh: _refreshAllUsers,
                child: query.isEmpty
                    ? (historyEntries.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: const EdgeInsets.fromLTRB(20, 48, 20, 110),
                            children: [
                              Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.person_search_rounded,
                                      size: 48,
                                      color: ThemeController
                                          .instance.secondaryTextColor
                                          .withValues(alpha: 0.7),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Cari teman berdasarkan nama\natau @username',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        color: ThemeController
                                            .instance.secondaryTextColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
                            itemCount: historyEntries.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 14),
                            itemBuilder: (context, index) {
                              return _buildHistoryItem(
                                historyEntries[index],
                                isDark,
                              );
                            },
                          ))
                    : (results.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: const EdgeInsets.fromLTRB(20, 48, 20, 110),
                            children: [
                              Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.search_off_rounded,
                                      size: 48,
                                      color: ThemeController
                                          .instance.secondaryTextColor
                                          .withValues(alpha: 0.7),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Akun "$query" tidak ditemukan',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        color: ThemeController
                                            .instance.secondaryTextColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
                            itemCount: results.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 16),
                            itemBuilder: (context, index) {
                              return _buildCreatorItem(results[index], isDark);
                            },
                          )),
              ),
            ),
          ],
        ),
      ),
    );
      },
    );
  }

  Widget _buildHistoryItem(Map<String, dynamic> entry, bool isDark) {
    final nameColor = ThemeController.instance.primaryTextColor;
    final subColor = ThemeController.instance.secondaryTextColor;
    final name = (entry['username'] ?? 'Pengguna').toString();
    final handle = (entry['handle'] ?? '').toString().trim();
    final subtitle = (entry['subtitle'] ?? '').toString().trim();
    final subText = handle.isNotEmpty ? handle : subtitle;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: GestureDetector(
            onTap: () => _openProfile(entry),
            behavior: HitTestBehavior.opaque,
            child: Row(
              children: [
                UserAvatarImage(
                  imageUrl: (entry['avatarUrl'] ?? '').toString(),
                  size: 50,
                  backgroundColor: isDark
                      ? const Color(0xFF394631)
                      : const Color(0xFFE2E8F0),
                  iconColor: nameColor,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          color: nameColor,
                        ),
                      ),
                      if (subText.isNotEmpty)
                        Text(
                          subText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            color: subColor,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: 'Hapus dari riwayat',
          onPressed: () => _removeSearchHistoryItem(entry),
          icon: Icon(
            Icons.close_rounded,
            size: 20,
            color: subColor,
          ),
        ),
      ],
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
    final nameColor = ThemeController.instance.primaryTextColor;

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
                if ((creator['handle'] ?? '').toString().trim().isNotEmpty)
                  Text(
                    (creator['handle'] ?? '').toString().trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w400,
                      color: ThemeController.instance.secondaryTextColor,
                    ),
                  ),
                const SizedBox(height: 2),
                Text(
                  '${creator['followers']} Pengikut',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: ThemeController.instance.primaryTextColor,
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
