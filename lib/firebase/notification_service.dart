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

/// Model data riwayat notifikasi (FCM maupun aktivitas in-app) yang tersimpan di Firestore.
class PushNotificationEntry {
  final String id;
  final String title;
  final String body;
  final String type; // 'fcm' | 'like' | 'comment' | 'chat' | 'report' | 'follow'
  final bool isRead;
  final DateTime receivedAt;

  const PushNotificationEntry({
    required this.id,
    required this.title,
    required this.body,
    this.type = 'fcm',
    this.isRead = false,
    required this.receivedAt,
  });

  PushNotificationEntry copyWith({
    String? id,
    String? title,
    String? body,
    String? type,
    bool? isRead,
    DateTime? receivedAt,
  }) {
    return PushNotificationEntry(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      type: type ?? this.type,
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
      isRead: data['isRead'] == true,
      receivedAt: receivedAt,
    );
  }
}

/// Layanan Push Notification (FCM + Local Notifications + Cloud Firestore persistence).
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
    'qcumber_push_channel',
    'Qcumber Notifikasi',
    description: 'Notifikasi aktivitas dan pembaruan dari Qcumber.',
    importance: Importance.high,
  );

  bool _initialized = false;
  String? _fcmToken;
  String? _boundUid;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _notifSub;
  final List<PushNotificationEntry> _incomingNotifications = [];

  String? get fcmToken => _fcmToken;
  List<PushNotificationEntry> get incomingNotifications =>
      List.unmodifiable(_incomingNotifications);
  int get unreadCount =>
      _incomingNotifications.where((item) => !item.isRead).length;

  /// Inisialisasi FCM, izin notifikasi, local notifications, dan listener Firestore per akun.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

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

      // Pantau perubahan akun login agar riwayat notif sinkron per UID
      _authSub = _auth.authStateChanges().listen((user) {
        _bindUserNotifications(user?.uid);
        if (user != null && _fcmToken != null) {
          _saveTokenToFirestore(_fcmToken!);
        }
      });
      _bindUserNotifications(_auth.currentUser?.uid);

      // Pesan masuk saat aplikasi sedang dibuka (foreground)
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

      // Pesan diklik saat aplikasi di background
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        _recordFcmMessage(message);
      });

      // Pesan yang membuka aplikasi dari kondisi terminated
      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        _recordFcmMessage(initialMessage);
      }
    } catch (e) {
      debugPrint('[NotificationService] Gagal inisialisasi FCM: $e');
    }
  }

  void _bindUserNotifications(String? uid) {
    if (_boundUid == uid) return;
    _boundUid = uid;
    _notifSub?.cancel();
    _notifSub = null;

    if (uid == null) {
      _incomingNotifications.clear();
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
          final items = snapshot.docs
              .map((doc) => PushNotificationEntry.fromFirestore(doc.id, doc.data()))
              .toList();
          _incomingNotifications
            ..clear()
            ..addAll(items);
          notifyListeners();
        },
        onError: (e) {
          debugPrint('[NotificationService] Listener Firestore gagal: $e');
        },
      );
    } catch (e) {
      debugPrint('[NotificationService] Gagal bind notifikasi: $e');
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
    final id = message.messageId ?? DateTime.now().microsecondsSinceEpoch.toString();
    final title = message.notification?.title ??
        message.data['title']?.toString() ??
        'Notifikasi Qcumber';
    final body = message.notification?.body ??
        message.data['body']?.toString() ??
        'Ada pembaruan baru untuk Anda.';
    final type = message.data['type']?.toString() ?? 'fcm';

    await _storeNotification(id: id, title: title, body: body, type: type);
  }

  /// Mencatat notifikasi aktivitas in-app (like, comment, chat, report, follow)
  /// ke Firestore `users/{uid}/notifications` dan state lokal.
  Future<void> recordActivity({
    required String title,
    required String body,
    required String type,
    bool showBanner = false,
  }) async {
    final id = '${type}_${DateTime.now().microsecondsSinceEpoch}';
    await _storeNotification(id: id, title: title, body: body, type: type);
    if (showBanner) {
      await _showLocalBanner(id: id.hashCode, title: title, body: body);
    }
  }

  Future<void> _storeNotification({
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

  /// Menghapus satu notifikasi dari state lokal dan Firestore.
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
            importance: Importance.high,
            priority: Priority.high,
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
    super.dispose();
  }
}
