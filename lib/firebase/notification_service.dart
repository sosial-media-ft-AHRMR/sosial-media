import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../firebase_options.dart';
import '../fitur pendukung/notifikasi_page.dart';
import '../models/post_item.dart';
import '../pembuatan_feed/post_detail_page.dart';
import '../profil/user_profil_page.dart';
import '../screens/chat_room_screen.dart';
import '../services/api_service.dart';
import 'social_service.dart';

/// Handler top-level untuk pesan FCM yang diterima saat aplikasi di background/terminated.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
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

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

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
  bool _isMainUiReady = false;
  bool _isNavigatingFromNotification = false;
  String? _fcmToken;
  String? _boundUid;
  String? activeChatPeerUid;
  bool _permissionGranted = true;
  Map<String, dynamic>? _pendingNavigationData;
  final Set<String> _recentBannerKeys = <String>{};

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
      await _localNotifications.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          _queueOrHandleRawPayload(response.payload);
        },
      );

      if (!kIsWeb) {
        final launchDetails =
            await _localNotifications.getNotificationAppLaunchDetails();
        if (launchDetails?.didNotificationLaunchApp == true) {
          _queueOrHandleRawPayload(
            launchDetails?.notificationResponse?.payload,
          );
        }
      }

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
        if (user != null) {
          if (_fcmToken != null && _fcmToken!.isNotEmpty) {
            _saveTokenToFirestore(_fcmToken!);
          } else {
            unawaited(refreshToken());
          }
        }
      });
      _bindUserStreams(_auth.currentUser?.uid);

      // Pesan FCM masuk saat aplikasi sedang dibuka (foreground)
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        _recordFcmMessage(message);

        final payloadMap = _normalizeNavigationData(message.data);
        final notifId = payloadMap['notifId']?.toString() ?? message.messageId;
        if (notifId != null && notifId.isNotEmpty) {
          payloadMap['notifId'] = notifId;
        }
        final type = payloadMap['type']?.toString() ?? 'fcm';
        final actorUid = payloadMap['actorUid']?.toString();

        // Redam pop-up bila pengguna sedang membuka ruang chat pengirim tersebut
        if (type == 'chat' &&
            activeChatPeerUid != null &&
            actorUid == activeChatPeerUid) {
          return;
        }

        _showLocalBanner(
          id: (notifId ?? message.hashCode.toString()).hashCode,
          title: message.notification?.title ??
              message.data['title']?.toString() ??
              'Qcumber',
          body: message.notification?.body ??
              message.data['body']?.toString() ??
              'Ada notifikasi baru.',
          dedupKey: notifId,
          payloadData: payloadMap,
        );
      });

      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        _recordFcmMessage(message);
        _queueOrHandleDataMap(message.data);
      });

      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        _recordFcmMessage(initialMessage);
        _queueOrHandleDataMap(initialMessage.data);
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
                final targetId = data['targetId']?.toString();

                // Redam pop-up pesan bila pengguna sedang membuka ruang chat pengirim tersebut
                if (type == 'chat' &&
                    activeChatPeerUid != null &&
                    actorUid == activeChatPeerUid) {
                  continue;
                }

                final resolvedPeerUid = (type == 'chat' || type == 'call')
                    ? (actorUid ?? targetId)
                    : (type == 'follow' ? (actorUid ?? targetId) : null);
                final resolvedChatId = (type == 'chat' &&
                        resolvedPeerUid != null &&
                        resolvedPeerUid.isNotEmpty)
                    ? SocialService.buildChatId(uid, resolvedPeerUid)
                    : null;

                _showLocalBanner(
                  id: change.doc.id.hashCode,
                  title: (data['title'] ?? 'Qcumber').toString(),
                  body: (data['body'] ?? 'Ada notifikasi baru.').toString(),
                  dedupKey: change.doc.id,
                  payloadData: {
                    'notifId': change.doc.id,
                    'type': type,
                    if (targetId != null && targetId.isNotEmpty)
                      'targetId': targetId,
                    if (actorUid != null && actorUid.isNotEmpty)
                      'actorUid': actorUid,
                    if (resolvedPeerUid != null && resolvedPeerUid.isNotEmpty)
                      'peerUid': resolvedPeerUid,
                    if (resolvedChatId != null && resolvedChatId.isNotEmpty)
                      'chatId': resolvedChatId,
                    if (type == 'like' || type == 'comment' || type == 'post')
                      if (targetId != null && targetId.isNotEmpty)
                        'postId': targetId,
                  },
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

  /// Mengambil token FCM secara aman tanpa memblokir proses login bila offline.
  Future<String?> getTokenSafe({
    Duration timeout = const Duration(seconds: 2),
  }) async {
    if (_fcmToken != null && _fcmToken!.isNotEmpty) {
      return _fcmToken;
    }
    try {
      return await refreshToken().timeout(timeout, onTimeout: () => _fcmToken);
    } catch (_) {
      return _fcmToken;
    }
  }

  /// Menghapus fcmToken dari Firestore users/{uid} & MySQL saat user logout.
  Future<void> clearTokenOnLogout({String? uid}) async {
    final targetUid = (uid ?? _auth.currentUser?.uid ?? '').trim();
    _isMainUiReady = false;
    _pendingNavigationData = null;

    if (targetUid.isEmpty) return;

    try {
      await _firestore.collection('users').doc(targetUid).update({
        'fcmToken': FieldValue.delete(),
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('[NotificationService] Gagal hapus fcmToken saat logout: $e');
    }

    unawaited(ApiService.updateFcmToken(uid: targetUid, fcmToken: ''));
  }

  Future<void> _saveTokenToFirestore(String token) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;
      await _firestore.collection('users').doc(user.uid).set({
        'fcmToken': token,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      unawaited(ApiService.updateFcmToken(uid: user.uid, fcmToken: token));
    } catch (_) {}
  }

  Future<void> _recordFcmMessage(RemoteMessage message) async {
    final normalized = _normalizeNavigationData(message.data);
    final id = normalized['notifId']?.toString() ??
        message.messageId ??
        DateTime.now().microsecondsSinceEpoch.toString();
    final title = message.notification?.title ??
        message.data['title']?.toString() ??
        'Notifikasi Qcumber';
    final body = message.notification?.body ??
        message.data['body']?.toString() ??
        'Ada pembaruan baru untuk Anda.';
    final type = normalized['type']?.toString() ?? 'fcm';
    final actorUid = normalized['actorUid']?.toString();
    final targetId = normalized['targetId']?.toString();

    await _storeIncomingNotification(
      id: id,
      title: title,
      body: body,
      type: type,
      actorUid: actorUid,
      targetId: targetId,
    );
  }

  /// Mengirim notifikasi ke akun PENERIMA (`users/{targetUid}/notifications`)
  /// sekaligus memicu pengiriman FCM push notification secara non-blocking via qcumber-api.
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

    final isChatOrCall = type == 'chat' || type == 'call';
    final isPostEvent = type == 'like' || type == 'comment' || type == 'post';
    final resolvedPeerUid = (isChatOrCall || type == 'follow') ? user.uid : null;
    final resolvedChatId =
        type == 'chat' ? SocialService.buildChatId(user.uid, targetUid) : null;
    final resolvedPostId = isPostEvent ? targetId : null;

    unawaited(
      ApiService.sendPushNotification(
        targetUid: targetUid,
        title: title,
        body: body,
        type: type,
        targetId: targetId,
        actorUid: user.uid,
        chatId: resolvedChatId,
        peerUid: resolvedPeerUid,
        postId: resolvedPostId,
      ),
    );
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
      await _showLocalBanner(
        id: id.hashCode,
        title: title,
        body: body,
        dedupKey: id,
        payloadData: {
          'type': type,
          if (targetId != null && targetId.isNotEmpty) 'targetId': targetId,
        },
      );
    }
  }

  /// Tombol tes notifikasi pop-up HP untuk memudahkan demo presentasi.
  Future<void> sendTestPopupNotification() async {
    final id = 'test_${DateTime.now().microsecondsSinceEpoch}';
    const title = 'Tes Notifikasi Qcumber';
    const body = 'Notifikasi pop-up HP berfungsi dengan baik!';
    await _showLocalBanner(
      id: id.hashCode,
      title: title,
      body: body,
      dedupKey: id,
      payloadData: {
        'notifId': id,
        'type': 'fcm',
      },
    );
  }

  Future<void> _storeIncomingNotification({
    required String id,
    required String title,
    required String body,
    required String type,
    String? actorUid,
    String? targetId,
  }) async {
    final alreadyExists = _incomingNotifications.any((item) => item.id == id);
    if (alreadyExists) {
      return;
    }

    _incomingNotifications.insert(
      0,
      PushNotificationEntry(
        id: id,
        title: title,
        body: body,
        type: type,
        actorUid: actorUid,
        targetId: targetId,
        isRead: false,
        receivedAt: DateTime.now(),
      ),
    );
    notifyListeners();

    try {
      final user = _auth.currentUser;
      if (user == null) return;
      final docRef = _firestore
          .collection('users')
          .doc(user.uid)
          .collection('notifications')
          .doc(id);
      final existing = await docRef.get();
      if (existing.exists) return;

      await docRef.set({
        'title': title,
        'body': body,
        'type': type,
        if (actorUid != null && actorUid.isNotEmpty) 'actorUid': actorUid,
        if (targetId != null && targetId.isNotEmpty) 'targetId': targetId,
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

  /// Menandai MainScaffold telah siap menerima navigasi deep-link notifikasi.
  Future<void> markMainUiReadyAndConsumePending() async {
    _isMainUiReady = true;
    final pending = _pendingNavigationData;
    if (pending != null && _auth.currentUser != null) {
      _pendingNavigationData = null;
      await _navigateFromData(pending);
    }
  }

  Map<String, dynamic> _normalizeNavigationData(Map<String, dynamic> raw) {
    String? pick(List<String> keys) {
      for (final key in keys) {
        final v = raw[key]?.toString().trim();
        if (v != null && v.isNotEmpty) return v;
      }
      return null;
    }

    final type = pick(['type']) ?? 'fcm';
    final notifId = pick(['notifId', 'notif_id']);
    final actorUid = pick(['actorUid', 'actor_uid']);
    final peerUid = pick(['peerUid', 'peer_uid']);
    final chatId = pick(['chatId', 'chat_id']);
    final postId = pick(['postId', 'post_id']);
    final targetId = pick(['targetId', 'target_id']) ?? postId ?? peerUid;

    return <String, dynamic>{
      'type': type,
      'notifId': ?notifId,
      'actorUid': ?actorUid,
      'peerUid': ?peerUid,
      'chatId': ?chatId,
      'postId': ?postId,
      'targetId': ?targetId,
    };
  }

  void _queueOrHandleRawPayload(String? rawPayload) {
    if (rawPayload == null || rawPayload.trim().isEmpty) {
      _queueOrHandleDataMap({'type': 'fcm'});
      return;
    }
    try {
      final decoded = jsonDecode(rawPayload);
      if (decoded is Map) {
        _queueOrHandleDataMap(Map<String, dynamic>.from(decoded));
        return;
      }
    } catch (_) {}
    _queueOrHandleDataMap({'type': 'fcm'});
  }

  void _queueOrHandleDataMap(Map<String, dynamic> rawData) {
    final normalized = _normalizeNavigationData(rawData);
    if (!_isMainUiReady ||
        navigatorKey.currentState == null ||
        _auth.currentUser == null) {
      _pendingNavigationData = normalized;
      return;
    }
    unawaited(_navigateFromData(normalized));
  }

  String? _resolvePeerUid(Map<String, dynamic> data, String myUid) {
    final candidates = <String?>[
      data['actorUid']?.toString(),
      data['peerUid']?.toString(),
      data['targetId']?.toString(),
    ];
    for (final c in candidates) {
      final trimmed = c?.trim() ?? '';
      if (trimmed.isNotEmpty && trimmed != myUid) {
        return trimmed;
      }
    }
    final chatId = data['chatId']?.toString().trim() ?? '';
    if (chatId.contains('_')) {
      for (final part in chatId.split('_')) {
        if (part.isNotEmpty && part != myUid) {
          return part;
        }
      }
    }
    return null;
  }

  Future<PostItem?> _findOrFetchPost(String postId) async {
    final localMatches = PostRepository.postsNotifier.value
        .where((p) => p.id == postId)
        .toList();
    if (localMatches.isNotEmpty) {
      return localMatches.first;
    }

    try {
      final doc = await _firestore
          .collection('posts')
          .doc(postId)
          .get()
          .timeout(const Duration(seconds: 4));
      final d = doc.data();
      if (!doc.exists || d == null) return null;
      return PostItem(
        id: doc.id,
        ownerUid: d['ownerUid']?.toString(),
        username: (d['username'] ?? 'Pengguna').toString(),
        location: (d['locationName'] ?? 'Indonesia').toString(),
        latitude: (d['latitude'] as num?)?.toDouble(),
        longitude: (d['longitude'] as num?)?.toDouble(),
        userAvatarUrl: (d['userAvatarUrl'] ?? '').toString(),
        postImageUrl: (d['imageUrl'] ?? '').toString(),
        timeAgo: 'Baru saja',
        caption: (d['caption'] ?? '').toString(),
        isVerified: true,
        isFromFirestore: true,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _navigateFromData(Map<String, dynamic> data) async {
    if (_isNavigatingFromNotification) return;
    _isNavigatingFromNotification = true;

    try {
      final nav = navigatorKey.currentState;
      final myUid = _auth.currentUser?.uid ?? '';
      if (nav == null || myUid.isEmpty) return;

      final notifId = data['notifId']?.toString();
      if (notifId != null && notifId.isNotEmpty) {
        unawaited(markAsRead(notifId));
      }

      final type = (data['type'] ?? 'fcm').toString();

      if (type == 'chat' || type == 'call') {
        final peerUid = _resolvePeerUid(data, myUid);
        if (peerUid != null && peerUid.isNotEmpty) {
          AppUserProfile? profile;
          try {
            profile = await SocialService.instance
                .fetchUserProfile(peerUid)
                .timeout(const Duration(seconds: 3));
          } catch (_) {}
          navigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (_) => ChatRoomScreen(
                contactName: profile?.name ?? 'Teman',
                avatarAsset: profile?.photoUrl ?? '',
                peerUid: peerUid,
                peerUsername: profile?.username ?? '',
              ),
            ),
          );
          return;
        }
      }

      if (type == 'like' || type == 'comment' || type == 'post') {
        final postId =
            (data['postId'] ?? data['targetId'])?.toString().trim() ?? '';
        if (postId.isNotEmpty) {
          final post = await _findOrFetchPost(postId);
          if (post != null) {
            navigatorKey.currentState?.push(
              MaterialPageRoute(
                builder: (_) => PostDetailPage(post: post),
              ),
            );
            return;
          }
        }
      }

      if (type == 'follow') {
        final peerUid = _resolvePeerUid(data, myUid);
        if (peerUid != null && peerUid.isNotEmpty) {
          AppUserProfile? profile;
          try {
            profile = await SocialService.instance
                .fetchUserProfile(peerUid)
                .timeout(const Duration(seconds: 3));
          } catch (_) {}
          final resolvedProfile = profile;
          if (resolvedProfile != null) {
            navigatorKey.currentState?.push(
              MaterialPageRoute(
                builder: (_) => UserProfilePage(
                  creatorData: resolvedProfile.toCreatorMap(),
                  showBackButton: true,
                ),
              ),
            );
            return;
          }
        }
      }

      navigatorKey.currentState?.push(
        MaterialPageRoute(builder: (_) => const NotifikasiPage()),
      );
    } catch (e) {
      debugPrint('[NotificationService] Gagal navigasi dari notifikasi: $e');
    } finally {
      _isNavigatingFromNotification = false;
    }
  }

  Future<void> _showLocalBanner({
    required int id,
    required String title,
    required String body,
    String? dedupKey,
    Map<String, dynamic>? payloadData,
  }) async {
    if (dedupKey != null && dedupKey.isNotEmpty) {
      if (_recentBannerKeys.contains(dedupKey)) return;
      _recentBannerKeys.add(dedupKey);
      if (_recentBannerKeys.length > 100) {
        _recentBannerKeys.remove(_recentBannerKeys.first);
      }
    }

    try {
      final payload = (payloadData != null && payloadData.isNotEmpty)
          ? jsonEncode(payloadData)
          : null;
      await _localNotifications.show(
        id: id,
        title: title,
        body: body,
        payload: payload,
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
