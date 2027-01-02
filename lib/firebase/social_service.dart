import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../services/api_service.dart';
import 'notification_service.dart';

/// Model ringkas profil pengguna dari Cloud Firestore (`users/{uid}`)
class AppUserProfile {
  final String uid;
  final String name;
  final String username;
  final String email;
  final String photoUrl;
  final String coverUrl;
  final String bio;
  final String fcmToken;
  final int followersCount;
  final int followingCount;
  final DateTime? createdAt;
  final bool isOnline;
  final DateTime? lastActiveAt;
  final bool showActivityStatus;

  const AppUserProfile({
    required this.uid,
    required this.name,
    required this.username,
    required this.email,
    this.photoUrl = '',
    this.coverUrl = '',
    this.bio = '',
    this.fcmToken = '',
    this.followersCount = 0,
    this.followingCount = 0,
    this.createdAt,
    this.isOnline = false,
    this.lastActiveAt,
    this.showActivityStatus = true,
  });

  /// Status aktif real-time: wajib `isOnline == true`, `showActivityStatus == true`,
  /// dan heartbeat `lastActiveAt` masih segar (<= 3 menit).
  bool get isEffectivelyOnline {
    if (!showActivityStatus || !isOnline || lastActiveAt == null) {
      return false;
    }
    return DateTime.now().difference(lastActiveAt!).abs() <=
        const Duration(minutes: 3);
  }

  factory AppUserProfile.fromMap(String docId, Map<String, dynamic> map) {
    final rawName = (map['name'] ?? '').toString().trim();
    final rawEmail = (map['email'] ?? '').toString().trim();
    final rawUsername = (map['username'] ?? '').toString().trim();

    final name = rawName.isNotEmpty
        ? rawName
        : (rawEmail.contains('@') ? rawEmail.split('@').first : 'Pengguna');
    final username = rawUsername.isNotEmpty
        ? (rawUsername.startsWith('@') ? rawUsername : '@$rawUsername')
        : '@${name.replaceAll(RegExp(r'\s+'), '').toLowerCase()}';

    int parseInt(dynamic v) {
      if (v is int) return v < 0 ? 0 : v;
      if (v is num) return v.toInt() < 0 ? 0 : v.toInt();
      return int.tryParse(v?.toString() ?? '') ?? 0;
    }

    DateTime? parseDate(dynamic v) {
      if (v is Timestamp) return v.toDate();
      if (v is DateTime) return v;
      if (v is String && v.trim().isNotEmpty) return DateTime.tryParse(v.trim());
      return null;
    }

    return AppUserProfile(
      uid: (map['uid'] ?? docId).toString().trim().isNotEmpty
          ? (map['uid'] ?? docId).toString().trim()
          : docId,
      name: name,
      username: username,
      email: rawEmail,
      photoUrl: (map['photoUrl'] ?? map['photo_url'] ?? '').toString().trim(),
      coverUrl: (map['coverUrl'] ?? map['cover_url'] ?? '').toString().trim(),
      bio: (map['bio'] ?? 'Halo! Saya bergabung di Qcumber.').toString().trim(),
      fcmToken: (map['fcmToken'] ?? map['fcm_token'] ?? '').toString().trim(),
      followersCount: parseInt(map['followersCount']),
      followingCount: parseInt(map['followingCount']),
      createdAt: parseDate(map['createdAt'] ?? map['created_at']),
      isOnline: map['isOnline'] == true,
      lastActiveAt: parseDate(map['lastActiveAt']),
      showActivityStatus: map['showActivityStatus'] != false,
    );
  }

  Map<String, dynamic> toApiSyncMap() {
    return {
      'uid': uid,
      'name': name,
      'username': username,
      'email': email,
      if (photoUrl.isNotEmpty) 'photo_url': photoUrl,
      if (bio.isNotEmpty) 'bio': bio,
      if (fcmToken.isNotEmpty) 'fcm_token': fcmToken,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    };
  }

  Map<String, dynamic> toCreatorMap({bool isFollowing = false}) {
    return {
      'uid': uid,
      'isRealUser': true,
      'username': name,
      'handle': username,
      'email': email,
      'subtitle': email.isNotEmpty ? email : username,
      'followers': '$followersCount',
      'following': '$followingCount',
      'followersCount': followersCount,
      'followingCount': followingCount,
      'avatarUrl': photoUrl,
      'coverUrl': coverUrl.isNotEmpty ? coverUrl : 'assets/feed/qcumber_cover.png',
      'bio': bio,
      'isFollowing': isFollowing,
      'isVerified': false,
    };
  }
}

/// Model percakapan 1-on-1 dari Cloud Firestore (`chats/{chatId}`)
class FirestoreChatSummary {
  final String chatId;
  final String peerUid;
  final String peerName;
  final String peerUsername;
  final String peerPhotoUrl;
  final String lastMessage;
  final DateTime? lastMessageTime;

  const FirestoreChatSummary({
    required this.chatId,
    required this.peerUid,
    required this.peerName,
    required this.peerUsername,
    required this.peerPhotoUrl,
    required this.lastMessage,
    this.lastMessageTime,
  });

  String get formattedTime {
    final dt = lastMessageTime;
    if (dt == null) return '';
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      final hh = dt.hour.toString().padLeft(2, '0');
      final mm = dt.minute.toString().padLeft(2, '0');
      return '$hh.$mm';
    }
    final dd = dt.day.toString().padLeft(2, '0');
    final mo = dt.month.toString().padLeft(2, '0');
    return '$dd/$mo';
  }
}

/// Layanan sosial real-time berbasis Cloud Firestore:
/// - Pencarian akun teman (`users`)
/// - Saling Follow / Unfollow (`users/{uid}/following` & `followers`)
/// - Chat 1-on-1 real-time (`chats/{chatId}/messages`)
class SocialService {
  static final SocialService instance = SocialService._internal();
  SocialService._internal();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  String? get currentUid {
    try {
      return _auth.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  /// Membuat ID ruang chat deterministik agar 2 user selalu masuk room yang sama
  static String buildChatId(String uidA, String uidB) {
    final sorted = [uidA, uidB]..sort();
    return '${sorted[0]}_${sorted[1]}';
  }

  /// Stream semua pengguna terdaftar di Firestore (untuk pencarian teman)
  /// Sekaligus otomatis menyinkronkan ke REST API MySQL (`users_sync_batch.php`)
  /// agar seluruh akun terdaftar langsung terdata di Web Admin.
  String? _lastSyncedSignature;
  bool _isSyncingUsers = false;
  String? lastFirestoreError;

  Future<void> syncProfilesToApi(List<AppUserProfile> users) async {
    if (users.isEmpty || _isSyncingUsers) return;
    final signature = users
        .map((u) => '${u.uid}|${u.name}|${u.username}|${u.email}')
        .join(';');
    if (signature == _lastSyncedSignature) return;

    _isSyncingUsers = true;
    try {
      final ok = await ApiService.syncUsersBatch(
        users.map((u) => u.toApiSyncMap()).toList(),
      );
      if (ok) {
        _lastSyncedSignature = signature;
      }
    } finally {
      _isSyncingUsers = false;
    }
  }

  Future<void> syncAllUsersToApi() async {
    try {
      lastFirestoreError = null;
      final user = _auth.currentUser;
      if (user != null) {
        final docRef = _db.collection('users').doc(user.uid);
        final snap = await docRef.get();
        if (!snap.exists) {
          final cleanName =
              (user.displayName != null && user.displayName!.trim().isNotEmpty)
                  ? user.displayName!.trim()
                  : ((user.email ?? '').contains('@')
                      ? user.email!.split('@').first
                      : 'Pengguna Qcumber');
          final cleanEmail = user.email ?? '';
          final username = cleanEmail.contains('@')
              ? '@${cleanEmail.split('@').first}'
              : '@${cleanName.replaceAll(RegExp(r'\s+'), '').toLowerCase()}';
          await docRef.set({
            'uid': user.uid,
            'name': cleanName,
            'username': username,
            'email': cleanEmail,
            'photoUrl': user.photoURL ?? '',
            'bio': 'Halo! Saya bergabung di Qcumber.',
            'followersCount': 0,
            'followingCount': 0,
            'createdAt': FieldValue.serverTimestamp(),
            'lastLogin': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      }

      final snapshot = await _db.collection('users').get();
      final users = snapshot.docs
          .map((doc) => AppUserProfile.fromMap(doc.id, doc.data()))
          .toList();
      _lastSyncedSignature = null;
      await syncProfilesToApi(users);
    } catch (e) {
      lastFirestoreError = e.toString();
      debugPrint('SocialService.syncAllUsersToApi error: $e');
    }
  }

  Stream<List<AppUserProfile>> streamAllUsers() {
    return _db.collection('users').snapshots().map((snapshot) {
      lastFirestoreError = null;
      final users = snapshot.docs
          .map((doc) => AppUserProfile.fromMap(doc.id, doc.data()))
          .toList();
      users.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      syncProfilesToApi(users);
      return users;
    });
  }

  /// Stream profil satu pengguna (untuk counter Pengikut / Diikuti live)
  Stream<AppUserProfile?> streamUserProfile(String uid) {
    return _db.collection('users').doc(uid).snapshots().map((doc) {
      final data = doc.data();
      if (!doc.exists || data == null) return null;
      return AppUserProfile.fromMap(doc.id, data);
    });
  }

  /// Stream daftar UID yang sedang diikuti oleh [uid]
  Stream<Set<String>> streamFollowingIds(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('following')
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toSet())
        .handleError((e) {
      debugPrint('SocialService.streamFollowingIds error: $e');
    });
  }

  /// Stream status apakah [myUid] sedang mengikuti [targetUid]
  Stream<bool> streamIsFollowing({
    required String myUid,
    required String targetUid,
  }) {
    return _db
        .collection('users')
        .doc(myUid)
        .collection('following')
        .doc(targetUid)
        .snapshots()
        .map((doc) => doc.exists);
  }

  /// Toggle Follow / Unfollow secara atomik menggunakan Firestore Transaction
  /// Mengembalikan `true` jika setelah aksi statusnya menjadi **Mengikuti**
  Future<bool> toggleFollow({
    required String myUid,
    required String targetUid,
  }) async {
    if (myUid.isEmpty || targetUid.isEmpty || myUid == targetUid) {
      return false;
    }

    final myUserRef = _db.collection('users').doc(myUid);
    final targetUserRef = _db.collection('users').doc(targetUid);
    final myFollowingRef = myUserRef.collection('following').doc(targetUid);
    final targetFollowerRef = targetUserRef.collection('followers').doc(myUid);

    final isNowFollowing = await _db.runTransaction<bool>((tx) async {
      final followingSnap = await tx.get(myFollowingRef);
      final myUserSnap = await tx.get(myUserRef);
      final targetUserSnap = await tx.get(targetUserRef);

      if (!targetUserSnap.exists) {
        throw StateError('Akun pengguna tujuan tidak ditemukan.');
      }

      final myFollowingCount =
          ((myUserSnap.data()?['followingCount'] as num?) ?? 0).toInt();
      final targetFollowersCount =
          ((targetUserSnap.data()?['followersCount'] as num?) ?? 0).toInt();

      if (followingSnap.exists) {
        tx.delete(myFollowingRef);
        tx.delete(targetFollowerRef);
        tx.set(
          myUserRef,
          {
            'followingCount': myFollowingCount > 0 ? myFollowingCount - 1 : 0,
          },
          SetOptions(merge: true),
        );
        tx.set(
          targetUserRef,
          {
            'followersCount':
                targetFollowersCount > 0 ? targetFollowersCount - 1 : 0,
          },
          SetOptions(merge: true),
        );
        return false;
      } else {
        final now = FieldValue.serverTimestamp();
        tx.set(myFollowingRef, {'uid': targetUid, 'createdAt': now});
        tx.set(targetFollowerRef, {'uid': myUid, 'createdAt': now});
        tx.set(
          myUserRef,
          {'followingCount': myFollowingCount + 1},
          SetOptions(merge: true),
        );
        tx.set(
          targetUserRef,
          {'followersCount': targetFollowersCount + 1},
          SetOptions(merge: true),
        );
        return true;
      }
    });

    // Kirim notif ke penerima & catat ke Aktivitas Saya
    try {
      final mySnap = await myUserRef.get();
      final myName =
          (mySnap.data()?['name'] ?? _auth.currentUser?.displayName ?? 'Seseorang')
              .toString();
      final targetSnap = await targetUserRef.get();
      final targetName =
          (targetSnap.data()?['name'] ?? 'pengguna').toString();

      if (isNowFollowing) {
        await NotificationService.instance.sendNotificationToUser(
          targetUid: targetUid,
          title: '$myName mulai mengikuti Anda',
          body: 'Ketuk untuk melihat profil $myName.',
          type: 'follow',
          targetId: myUid,
        );
        await NotificationService.instance.recordActivity(
          title: 'Mulai mengikuti $targetName',
          body: 'Anda kini mengikuti $targetName.',
          type: 'follow',
          targetId: targetUid,
        );
      }
    } catch (e) {
      debugPrint('[SocialService] Gagal kirim notif/aktivitas follow: $e');
    }

    return isNowFollowing;
  }

  /// Mengambil satu profil pengguna dari Firestore (`users/{uid}`)
  Future<AppUserProfile?> fetchUserProfile(String uid) async {
    if (uid.trim().isEmpty) return null;
    try {
      final doc = await _db.collection('users').doc(uid).get();
      if (!doc.exists || doc.data() == null) return null;
      return AppUserProfile.fromMap(doc.id, doc.data()!);
    } catch (_) {
      return null;
    }
  }

  /// Stream daftar ruang chat milik [myUid], diurutkan dari pesan terbaru
  Stream<List<FirestoreChatSummary>> streamUserChats(String myUid) {
    return _db
        .collection('chats')
        .where('participants', arrayContains: myUid)
        .snapshots()
        .map((snapshot) {
      final list = <FirestoreChatSummary>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final participants = (data['participants'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const [];
        final peerUid = participants.firstWhere(
          (id) => id != myUid,
          orElse: () => '',
        );
        if (peerUid.isEmpty) continue;

        final infoMap = data['participantInfo'] is Map
            ? Map<String, dynamic>.from(data['participantInfo'] as Map)
            : const <String, dynamic>{};
        final peerInfo = infoMap[peerUid] is Map
            ? Map<String, dynamic>.from(infoMap[peerUid] as Map)
            : const <String, dynamic>{};

        DateTime? lastTime;
        final rawTs = data['lastMessageTime'] ?? data['updatedAt'];
        if (rawTs is Timestamp) {
          lastTime = rawTs.toDate();
        }

        final rawLastMessage = (data['lastMessage'] ?? '').toString();
        final cleanLastMessage = rawLastMessage.contains('meet.jit.si')
            ? rawLastMessage.split('\n').first.trim()
            : rawLastMessage;

        list.add(
          FirestoreChatSummary(
            chatId: doc.id,
            peerUid: peerUid,
            peerName: (peerInfo['name'] ?? 'Teman').toString(),
            peerUsername: (peerInfo['username'] ?? '').toString(),
            peerPhotoUrl: (peerInfo['photoUrl'] ?? '').toString(),
            lastMessage: cleanLastMessage,
            lastMessageTime: lastTime,
          ),
        );
      }

      list.sort((a, b) {
        final ta = a.lastMessageTime?.millisecondsSinceEpoch ?? 0;
        final tb = b.lastMessageTime?.millisecondsSinceEpoch ?? 0;
        return tb.compareTo(ta);
      });
      return list;
    });
  }

  /// Stream pesan real-time di dalam 1 ruang chat
  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> streamMessages(
    String chatId,
  ) {
    return _db
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snap) => snap.docs);
  }

  /// Mengirim pesan ke Cloud Firestore dan memperbarui metadata `chats/{chatId}`
  Future<void> sendMessage({
    required String peerUid,
    required String peerName,
    String peerUsername = '',
    String peerPhotoUrl = '',
    required String text,
    String type = 'text',
    String? imageAsset,
    String? fileName,
    String? filePath,
    String? fileData,
    int? fileSize,
    String? audioData,
    int? audioDuration,
    double? latitude,
    double? longitude,
    String? locationName,
    String? roomUrl,
    bool? isVideo,
  }) async {
    final user = _auth.currentUser;
    if (user == null || peerUid.isEmpty || peerUid == user.uid) return;

    final myUid = user.uid;
    final myProfileSnap = await _db.collection('users').doc(myUid).get();
    final myData = myProfileSnap.data() ?? {};
    final myName = (myData['name'] ?? user.displayName ?? 'Pengguna').toString();
    final myUsername = (myData['username'] ?? '').toString();
    final myPhotoUrl = (myData['photoUrl'] ?? user.photoURL ?? '').toString();

    final chatId = buildChatId(myUid, peerUid);
    final chatRef = _db.collection('chats').doc(chatId);
    final msgRef = chatRef.collection('messages').doc();

    String previewText = text.trim();
    if (type == 'call') {
      previewText = isVideo == true ? 'Panggilan video' : 'Panggilan suara';
    } else if (type == 'audio') {
      previewText = 'Pesan suara';
    } else if (previewText.isEmpty) {
      if (type == 'image') {
        previewText = '📷 Foto';
      } else if (type == 'file') {
        previewText = '📄 ${fileName ?? 'Dokumen'}';
      } else if (type == 'location') {
        previewText = '📍 ${locationName ?? 'Lokasi'}';
      }
    }

    final sortedParticipants = [myUid, peerUid]..sort();
    final batch = _db.batch();
    batch.set(
      chatRef,
      {
        'participants': sortedParticipants,
        'participantInfo': {
          myUid: {
            'name': myName,
            'username': myUsername,
            'photoUrl': myPhotoUrl,
          },
          peerUid: {
            'name': peerName,
            'username': peerUsername,
            'photoUrl': peerPhotoUrl,
          },
        },
        'lastMessage': previewText,
        'lastSenderUid': myUid,
        'lastMessageTime': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    batch.set(msgRef, {
      'senderUid': myUid,
      'text': text.trim(),
      'type': type,
      if (imageAsset != null && imageAsset.isNotEmpty) 'imageAsset': imageAsset,
      if (fileName != null && fileName.isNotEmpty) 'fileName': fileName,
      if (filePath != null && filePath.isNotEmpty) 'filePath': filePath,
      if (fileData != null && fileData.isNotEmpty) 'fileData': fileData,
      if (fileSize != null) 'fileSize': fileSize,
      if (audioData != null && audioData.isNotEmpty) 'audioData': audioData,
      if (audioDuration != null) 'audioDuration': audioDuration,
      'latitude': ?latitude,
      'longitude': ?longitude,
      if (locationName != null && locationName.isNotEmpty)
        'locationName': locationName,
      if (roomUrl != null && roomUrl.isNotEmpty) 'roomUrl': roomUrl,
      if (isVideo != null) 'isVideo': isVideo,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();

    // Kirim notifikasi ke penerima (terpisah agar pesan tetap terkirim sukses)
    try {
      await NotificationService.instance.sendNotificationToUser(
        targetUid: peerUid,
        title: 'Pesan baru dari $myName',
        body: previewText,
        type: 'chat',
        targetId: peerUid,
      );
    } catch (e) {
      debugPrint('[SocialService] Gagal kirim notif chat: $e');
    }
  }

  /// Memperbarui status aktif/online pengguna yang sedang login di `users/{uid}`.
  Future<void> setOnlineStatus({required bool isOnline}) async {
    User? user;
    try {
      user = _auth.currentUser;
    } catch (_) {
      return;
    }
    if (user == null) return;
    try {
      await _db.collection('users').doc(user.uid).set({
        'isOnline': isOnline,
        if (isOnline) 'lastActiveAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// Mengambil riwayat pencarian akun milik [uid] dari Firestore (`users/{uid}.searchHistory`).
  Future<List<Map<String, dynamic>>> fetchSearchHistory(String uid) async {
    if (uid.trim().isEmpty) return const [];
    try {
      final doc = await _db.collection('users').doc(uid.trim()).get();
      final raw = doc.data()?['searchHistory'];
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Menyimpan daftar riwayat pencarian akun milik [uid] ke Firestore (`users/{uid}.searchHistory`).
  Future<void> saveSearchHistory(
    String uid,
    List<Map<String, dynamic>> history,
  ) async {
    if (uid.trim().isEmpty) return;
    try {
      await _db.collection('users').doc(uid.trim()).set({
        'searchHistory': history,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }
}
