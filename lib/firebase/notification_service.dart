import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Handler top-level untuk pesan FCM yang diterima saat aplikasi di background/terminated.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint('[FCM Background] Pesan diterima: ${message.messageId}');
}

/// Model data riwayat notifikasi masuk maupun aktivitas saya yang tersimpan di Firestore.
class PushNotificationEntry {
  final String id;
  final String title;
  final String body;
  final String type; // 'fcm' | 'like' | 'comment' | 'chat' | 'call' | 'report' | 'follow' | 'post' | 'profile'
  final String? actorUid;
  final String? targetId;
  final bool isRead;
  final DateTime receivedAt;

  const PushNotificationEntry({
    required this.id,
    required this.title,
    required this.body,
    this.type = 'fcm',
    this.actorUid,
    this.targetId,
    this.isRead = false,
    required this.receivedAt,
  });

  PushNotificationEntry copyWith({
    String? id,
    String? title,
    String? body,
    String? type,
    String? actorUid,
    String? targetId,
    bool? isRead,
    DateTime? receivedAt,
  }) {
    return PushNotificationEntry(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      type: type ?? this.type,
      actorUid: actorUid ?? this.actorUid,
      targetId: targetId ?? this.targetId,
      isRead: isRead ?? this.isRead,
      receivedAt: receivedAt ?? this.receivedAt,
    );
  }

  factory PushNotificationEntry.fromFirestore(
    String id,
    Map<String, dynamic> data,
  ) {
    DateTime receivedAt = DateTime.now();
    final rawTime = data['createdAt'];
    if (rawTime is Timestamp) {
      receivedAt = rawTime.toDate();
    } else if (rawTime is String) {
      receivedAt = DateTime.tryParse(rawTime) ?? DateTime.now();
    }

    return PushNotificationEntry(
      id: id,
      title: (data['title'] ?? 'Notifikasi Qcumber').toString(),
      body: (data['body'] ?? '').toString(),
      type: (data['type'] ?? 'fcm').toString(),
      actorUid: data['actorUid']?.toString(),
      targetId: data['targetId']?.toString(),
      isRead: data['isRead'] == true,
      receivedAt: receivedAt,
    );
  }
}

/// Layanan Push Notification (FCM + Local Notifications + Cloud Firestore persistence).
/// Memisahkan:
/// - `incomingNotifications` (`users/{uid}/notifications`): interaksi dari ORANG LAIN
/// - `activities` (`users/{uid}/activities`): aksi yang kita lakukan SENDIRI
class NotificationService extends ChangeNotifier {
  static final NotificationService instance = NotificationService._internal();
  NotificationService._internal();

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _androidChannel =
      AndroidNotificationChannel(
    'qcumber_push_channel_v2',
    'Qcumber Notifikasi',
    description: 'Notifikasi pesan, like, komentar, follow, dan panggilan dari Qcumber.',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  bool _initialized = false;
  bool _hasLoadedInitialNotifs = false;
  String? _fcmToken;
  String? _boundUid;
  String? activeChatPeerUid;
  bool _permissionGranted = true;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _notifSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _activitySub;

  final List<PushNotificationEntry> _incomingNotifications = [];
  final List<PushNotificationEntry> _activities = [];

  String? get fcmToken => _fcmToken;
  bool get permissionGranted => _permissionGranted;
  List<PushNotificationEntry> get incomingNotifications =>
      List.unmodifiable(_incomingNotifications);
  List<PushNotificationEntry> get activities => List.unmodifiable(_activities);

  int get unreadNotificationCount =>
      _incomingNotifications.where((item) => !item.isRead).length;
  int get unreadActivityCount =>
      _activities.where((item) => !item.isRead).length;

  /// Badge merah di ikon lonceng hanya menghitung Notifikasi dari orang lain yang belum dibaca.
  int get unreadCount => unreadNotificationCount;

  /// Inisialisasi FCM, izin notifikasi, local notifications, dan listener Firestore per akun.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      await requestNotificationPermission();

      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidInit);
      await _localNotifications.initialize(settings: initSettings);

      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_androidChannel);

      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      await refreshToken();

      _messaging.onTokenRefresh.listen((newToken) {
        _fcmToken = newToken;
        _saveTokenToFirestore(newToken);
        notifyListeners();
      });

      _authSub = _auth.authStateChanges().listen((user) {
        _bindUserStreams(user?.uid);
        if (user != null && _fcmToken != null) {
          _saveTokenToFirestore(_fcmToken!);
        }
      });
      _bindUserStreams(_auth.currentUser?.uid);

      // Pesan FCM masuk saat aplikasi sedang dibuka (foreground)
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        _recordFcmMessage(message);
        _showLocalBanner(
          id: message.hashCode,
          title: message.notification?.title ??
              message.data['title']?.toString() ??
              'Qcumber',
          body: message.notification?.body ??
              message.data['body']?.toString() ??
              'Ada notifikasi baru.',
        );
      });

      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        _recordFcmMessage(message);
      });

      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        _recordFcmMessage(initialMessage);
      }
    } catch (e) {
      debugPrint('[NotificationService] Gagal inisialisasi FCM: $e');
    }
  }

  /// Meminta izin notifikasi (Android 13+ POST_NOTIFICATIONS / Web).
  Future<bool> requestNotificationPermission() async {
    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      _permissionGranted =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional;
      if (!kIsWeb) {
        await _localNotifications
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
      }
      notifyListeners();
      return _permissionGranted;
    } catch (e) {
      debugPrint('[NotificationService] Gagal minta izin notifikasi: $e');
      return _permissionGranted;
    }
  }

  void _bindUserStreams(String? uid) {
    if (_boundUid == uid) return;
    _boundUid = uid;
    _hasLoadedInitialNotifs = false;
    _notifSub?.cancel();
    _notifSub = null;
    _activitySub?.cancel();
    _activitySub = null;

    if (uid == null) {
      _incomingNotifications.clear();
      _activities.clear();
      notifyListeners();
      return;
    }

    try {
      _notifSub = _firestore
          .collection('users')
          .doc(uid)
          .collection('notifications')
          .orderBy('createdAt', descending: true)
          .limit(50)
          .snapshots()
          .listen(
        (snapshot) {
          final isInitial = !_hasLoadedInitialNotifs;
          _hasLoadedInitialNotifs = true;

          // Munculkan pop-up HP real-time hanya untuk notifikasi BARU setelah muatan awal
          if (!isInitial) {
            for (final change in snapshot.docChanges) {
              if (change.type == DocumentChangeType.added) {
                final data = change.doc.data();
                if (data == null || data['isRead'] == true) continue;

                final type = (data['type'] ?? '').toString();
                final actorUid = data['actorUid']?.toString();

                // Redam pop-up pesan bila pengguna sedang membuka ruang chat pengirim tersebut
                if (type == 'chat' &&
                    activeChatPeerUid != null &&
                    actorUid == activeChatPeerUid) {
                  continue;
                }

                _showLocalBanner(
                  id: change.doc.id.hashCode,
                  title: (data['title'] ?? 'Qcumber').toString(),
                  body: (data['body'] ?? 'Ada notifikasi baru.').toString(),
                );
              }
            }
          }

          final items = snapshot.docs
              .map((doc) =>
                  PushNotificationEntry.fromFirestore(doc.id, doc.data()))
              .toList();
          _incomingNotifications
            ..clear()
            ..addAll(items);
          notifyListeners();
        },
        onError: (e) {
          debugPrint('[NotificationService] Listener notif gagal: $e');
        },
      );

      _activitySub = _firestore
          .collection('users')
          .doc(uid)
          .collection('activities')
          .orderBy('createdAt', descending: true)
          .limit(50)
          .snapshots()
          .listen(
        (snapshot) {
          final items = snapshot.docs
              .map((doc) =>
                  PushNotificationEntry.fromFirestore(doc.id, doc.data()))
              .toList();
          _activities
            ..clear()
            ..addAll(items);
          notifyListeners();
        },
        onError: (e) {
          debugPrint('[NotificationService] Listener aktivitas gagal: $e');
        },
      );
    } catch (e) {
      debugPrint('[NotificationService] Gagal bind streams: $e');
    }
  }

  /// Mengambil ulang FCM Token perangkat saat ini.
  Future<String?> refreshToken() async {
    try {
      _fcmToken = await _messaging.getToken();
      debugPrint('[FCM Token] $_fcmToken');
      if (_fcmToken != null) {
        await _saveTokenToFirestore(_fcmToken!);
      }
      notifyListeners();
      return _fcmToken;
    } catch (e) {
      debugPrint('[NotificationService] Gagal mengambil token: $e');
      return null;
    }
  }

  Future<void> _saveTokenToFirestore(String token) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;
      await _firestore.collection('users').doc(user.uid).set({
        'fcmToken': token,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  Future<void> _recordFcmMessage(RemoteMessage message) async {
    final id =
        message.messageId ?? DateTime.now().microsecondsSinceEpoch.toString();
    final title = message.notification?.title ??
        message.data['title']?.toString() ??
        'Notifikasi Qcumber';
    final body = message.notification?.body ??
        message.data['body']?.toString() ??
        'Ada pembaruan baru untuk Anda.';
    final type = message.data['type']?.toString() ?? 'fcm';

    await _storeIncomingNotification(
      id: id,
      title: title,
      body: body,
      type: type,
    );
  }

  /// Mengirim notifikasi ke akun PENERIMA (`users/{targetUid}/notifications`).
  /// Tidak akan mengirim ke diri sendiri.
  Future<void> sendNotificationToUser({
    required String? targetUid,
    required String title,
    required String body,
    required String type,
    String? targetId,
  }) async {
    final user = _auth.currentUser;
    if (user == null || targetUid == null || targetUid.trim().isEmpty) return;
    if (targetUid == user.uid) return; // Jangan kirim notif ke diri sendiri

    final id = '${type}_${DateTime.now().microsecondsSinceEpoch}';
    try {
      await _firestore
          .collection('users')
          .doc(targetUid)
          .collection('notifications')
          .doc(id)
          .set({
        'title': title,
        'body': body,
        'type': type,
        'actorUid': user.uid,
        if (targetId != null && targetId.isNotEmpty) 'targetId': targetId,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint(
          '[NotificationService] Gagal kirim notif ke $targetUid: $e');
    }
  }

  /// Mencatat aktivitas yang kita lakukan SENDIRI ke `users/{uid}/activities`.
  Future<void> recordActivity({
    required String title,
    required String body,
    required String type,
    String? targetId,
    bool showBanner = false,
  }) async {
    final id = 'act_${type}_${DateTime.now().microsecondsSinceEpoch}';

    final alreadyExists = _activities.any((item) => item.id == id);
    if (!alreadyExists) {
      _activities.insert(
        0,
        PushNotificationEntry(
          id: id,
          title: title,
          body: body,
          type: type,
          targetId: targetId,
          isRead: false,
          receivedAt: DateTime.now(),
        ),
      );
      notifyListeners();
    }

    try {
      final user = _auth.currentUser;
      if (user != null) {
        await _firestore
            .collection('users')
            .doc(user.uid)
            .collection('activities')
            .doc(id)
            .set({
          'title': title,
          'body': body,
          'type': type,
          if (targetId != null && targetId.isNotEmpty) 'targetId': targetId,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('[NotificationService] Gagal simpan aktivitas: $e');
    }

    if (showBanner) {
      await _showLocalBanner(id: id.hashCode, title: title, body: body);
    }
  }

  /// Tombol tes notifikasi pop-up HP untuk memudahkan demo presentasi.
  Future<void> sendTestPopupNotification() async {
    final id = 'test_${DateTime.now().microsecondsSinceEpoch}';
    const title = 'Tes Notifikasi Qcumber';
    const body = 'Notifikasi pop-up HP berfungsi dengan baik!';
    await _showLocalBanner(id: id.hashCode, title: title, body: body);
  }

  Future<void> _storeIncomingNotification({
    required String id,
    required String title,
    required String body,
    required String type,
  }) async {
    final alreadyExists = _incomingNotifications.any((item) => item.id == id);
    if (!alreadyExists) {
      _incomingNotifications.insert(
        0,
        PushNotificationEntry(
          id: id,
          title: title,
          body: body,
          type: type,
          isRead: false,
          receivedAt: DateTime.now(),
        ),
      );
      notifyListeners();
    }

    try {
      final user = _auth.currentUser;
      if (user == null) return;
      await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('notifications')
          .doc(id)
          .set({
        'title': title,
        'body': body,
        'type': type,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[NotificationService] Gagal simpan notif ke Firestore: $e');
    }
  }

  /// Menandai satu notifikasi sebagai sudah dibaca.
  Future<void> markAsRead(String id) async {
    final index = _incomingNotifications.indexWhere((item) => item.id == id);
    if (index != -1 && !_incomingNotifications[index].isRead) {
      _incomingNotifications[index] =
          _incomingNotifications[index].copyWith(isRead: true);
      notifyListeners();
    }

    try {
      final user = _auth.currentUser;
      if (user == null) return;
      await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('notifications')
          .doc(id)
          .update({'isRead': true});
    } catch (_) {}
  }

  /// Menandai seluruh notifikasi sebagai sudah dibaca.
  Future<void> markAllAsRead() async {
    final unreadIds = _incomingNotifications
        .where((item) => !item.isRead)
        .map((item) => item.id)
        .toList();
    if (unreadIds.isEmpty) return;

    for (var i = 0; i < _incomingNotifications.length; i++) {
      if (!_incomingNotifications[i].isRead) {
        _incomingNotifications[i] =
            _incomingNotifications[i].copyWith(isRead: true);
      }
    }
    notifyListeners();

    try {
      final user = _auth.currentUser;
      if (user == null) return;
      final batch = _firestore.batch();
      final col = _firestore
          .collection('users')
          .doc(user.uid)
          .collection('notifications');
      for (final id in unreadIds) {
        batch.update(col.doc(id), {'isRead': true});
      }
      await batch.commit();
    } catch (_) {}
  }

  /// Menghapus satu notifikasi.
  Future<void> deleteNotification(String id) async {
    _incomingNotifications.removeWhere((item) => item.id == id);
    notifyListeners();

    try {
      final user = _auth.currentUser;
      if (user == null) return;
      await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('notifications')
          .doc(id)
          .delete();
    } catch (_) {}
  }

  /// Menandai satu aktivitas sebagai sudah dibaca.
  Future<void> markActivityAsRead(String id) async {
    final index = _activities.indexWhere((item) => item.id == id);
    if (index != -1 && !_activities[index].isRead) {
      _activities[index] = _activities[index].copyWith(isRead: true);
      notifyListeners();
    }

    try {
      final user = _auth.currentUser;
      if (user == null) return;
      await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('activities')
          .doc(id)
          .update({'isRead': true});
    } catch (_) {}
  }

  /// Menandai seluruh aktivitas sebagai sudah dibaca.
  Future<void> markAllActivitiesAsRead() async {
    final unreadIds =
        _activities.where((item) => !item.isRead).map((item) => item.id).toList();
    if (unreadIds.isEmpty) return;

    for (var i = 0; i < _activities.length; i++) {
      if (!_activities[i].isRead) {
        _activities[i] = _activities[i].copyWith(isRead: true);
      }
    }
    notifyListeners();

    try {
      final user = _auth.currentUser;
      if (user == null) return;
      final batch = _firestore.batch();
      final col = _firestore
          .collection('users')
          .doc(user.uid)
          .collection('activities');
      for (final id in unreadIds) {
        batch.update(col.doc(id), {'isRead': true});
      }
      await batch.commit();
    } catch (_) {}
  }

  /// Menghapus satu aktivitas.
  Future<void> deleteActivity(String id) async {
    _activities.removeWhere((item) => item.id == id);
    notifyListeners();

    try {
      final user = _auth.currentUser;
      if (user == null) return;
      await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('activities')
          .doc(id)
          .delete();
    } catch (_) {}
  }

  Future<void> _showLocalBanner({
    required int id,
    required String title,
    required String body,
  }) async {
    try {
      await _localNotifications.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _androidChannel.id,
            _androidChannel.name,
            channelDescription: _androidChannel.description,
            importance: Importance.max,
            priority: Priority.max,
            playSound: true,
            enableVibration: true,
            ticker: 'Qcumber',
            icon: '@mipmap/ic_launcher',
          ),
        ),
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _notifSub?.cancel();
    _activitySub?.cancel();
    super.dispose();
  }
}
