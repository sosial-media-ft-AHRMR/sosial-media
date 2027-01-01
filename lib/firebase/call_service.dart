import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';

import 'notification_service.dart';
import 'social_service.dart';

/// Service panggilan suara/video real-time berbasis sinyal Cloud Firestore + ruang Jitsi Meet.
/// Menggunakan `url_launcher` sehingga berjalan di Android, Web, dan Desktop tanpa SDK native tambahan.
class CallService {
  static final CallService instance = CallService._internal();
  CallService._internal();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  /// Membuat URL ruang panggilan Jitsi Meet yang unik & aman
  static String buildRoomUrl({
    required String roomId,
    required bool isVideo,
  }) {
    final safeId = roomId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    final startVideoMuted = (!isVideo).toString();
    return 'https://meet.jit.si/qcumber-$safeId'
        '#config.prejoinPageEnabled=false&config.startWithVideoMuted=$startVideoMuted';
  }

  /// Membuat dokumen panggilan di `calls/{callId}` dan mengirim tautan panggilan ke ruang chat
  Future<String> startCall({
    required String peerUid,
    required String peerName,
    String peerUsername = '',
    String peerPhotoUrl = '',
    required bool isVideo,
  }) async {
    final user = _auth.currentUser;
    if (user == null || peerUid.isEmpty || peerUid == user.uid) {
      throw StateError('Pengguna belum login atau tujuan panggilan tidak valid.');
    }

    final myUid = user.uid;
    final chatId = SocialService.buildChatId(myUid, peerUid);
    final callRef = _db.collection('calls').doc();
    final roomId = '${chatId}_${DateTime.now().millisecondsSinceEpoch}';
    final roomUrl = buildRoomUrl(roomId: roomId, isVideo: isVideo);
    final sortedParticipants = [myUid, peerUid]..sort();

    await callRef.set({
      'callerUid': myUid,
      'calleeUid': peerUid,
      'participants': sortedParticipants,
      'isVideo': isVideo,
      'roomUrl': roomUrl,
      'status': 'ringing',
      'createdAt': FieldValue.serverTimestamp(),
    });

    final label = isVideo ? '📹 Panggilan video' : '📞 Panggilan suara';
    final callerName =
        (user.displayName != null && user.displayName!.trim().isNotEmpty)
            ? user.displayName!.trim()
            : 'Seseorang';

    // Kirim tautan ke ruang chat & notifikasi secara non-blocking agar panggilan tetap berjalan
    try {
      await SocialService.instance.sendMessage(
        peerUid: peerUid,
        peerName: peerName,
        peerUsername: peerUsername,
        peerPhotoUrl: peerPhotoUrl,
        text: '$label\nGabung panggilan: $roomUrl',
        type: 'text',
      );
    } catch (_) {}

    try {
      await NotificationService.instance.sendNotificationToUser(
        targetUid: peerUid,
        title: '$label dari $callerName',
        body: 'Ketuk untuk membuka ruang chat dan bergabung ke panggilan.',
        type: 'call',
        targetId: myUid,
      );
      await NotificationService.instance.recordActivity(
        title: '$label ke $peerName',
        body: 'Memulai panggilan dengan $peerName.',
        type: 'call',
        targetId: peerUid,
      );
    } catch (_) {}

    return roomUrl;
  }

  /// Membuka ruang panggilan Jitsi Meet di browser / aplikasi Jitsi
  Future<bool> openMeeting(String roomUrl) async {
    final uri = Uri.tryParse(roomUrl.trim());
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return false;
    }
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
