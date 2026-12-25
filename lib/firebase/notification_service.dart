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

/// Model data sederhana untuk riwayat push notification yang masuk di sesi ini.
class PushNotificationEntry {
  final String id;
  final String title;
  final String body;
  final DateTime receivedAt;

  const PushNotificationEntry({
    required this.id,
    required this.title,
    required this.body,
    required this.receivedAt,
  });
}

/// Layanan Push Notification (Firebase Cloud Messaging + Local Notifications)
class NotificationService extends ChangeNotifier {
  static final NotificationService instance = NotificationService._internal();
  NotificationService._internal();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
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
  final List<PushNotificationEntry> _incomingNotifications = [];

  String? get fcmToken => _fcmToken;
  List<PushNotificationEntry> get incomingNotifications =>
      List.unmodifiable(_incomingNotifications);

  /// Inisialisasi FCM, izin notifikasi, local notifications, dan listener pesan.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (!kIsWeb) {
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
      }

      await refreshToken();

      _messaging.onTokenRefresh.listen((newToken) {
        _fcmToken = newToken;
        _saveTokenToFirestore(newToken);
        notifyListeners();
      });

      // Pesan masuk saat aplikasi sedang dibuka (foreground)
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        _recordMessage(message);
        _showLocalBanner(message);
      });

      // Pesan diklik saat aplikasi di background
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        _recordMessage(message);
      });

      // Pesan yang membuka aplikasi dari kondisi terminated
      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        _recordMessage(initialMessage);
      }
    } catch (e) {
      debugPrint('[NotificationService] Gagal inisialisasi FCM: $e');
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
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'fcmToken': token,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  void _recordMessage(RemoteMessage message) {
    final id = message.messageId ?? DateTime.now().microsecondsSinceEpoch.toString();
    final alreadyExists = _incomingNotifications.any((item) => item.id == id);
    if (alreadyExists) return;

    final title = message.notification?.title ??
        message.data['title']?.toString() ??
        'Notifikasi Qcumber';
    final body = message.notification?.body ??
        message.data['body']?.toString() ??
        'Ada pembaruan baru untuk Anda.';

    _incomingNotifications.insert(
      0,
      PushNotificationEntry(
        id: id,
        title: title,
        body: body,
        receivedAt: DateTime.now(),
      ),
    );
    notifyListeners();
  }

  Future<void> _showLocalBanner(RemoteMessage message) async {
    final notification = message.notification;
    final title = notification?.title ??
        message.data['title']?.toString() ??
        'Qcumber';
    final body = notification?.body ??
        message.data['body']?.toString() ??
        'Ada notifikasi baru.';

    await _localNotifications.show(
      id: message.hashCode,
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
  }
}
