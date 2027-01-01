import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Model sederhana untuk item komentar dari API MySQL
class CommentItemData {
  final String id;
  final String postId;
  final String userUid;
  final String username;
  final String avatarUrl;
  final String commentText;
  final String createdAt;

  const CommentItemData({
    required this.id,
    required this.postId,
    required this.userUid,
    required this.username,
    required this.avatarUrl,
    required this.commentText,
    required this.createdAt,
  });

  factory CommentItemData.fromJson(Map<String, dynamic> json) {
    return CommentItemData(
      id: (json['id'] ?? '').toString(),
      postId: (json['post_id'] ?? '').toString(),
      userUid: (json['user_uid'] ?? '').toString(),
      username: (json['username'] ?? json['user_name'] ?? json['name'] ?? 'Pengguna').toString(),
      avatarUrl: (json['user_photo_url'] ??
              json['photo_url'] ??
              json['user_avatar_url'] ??
              '')
          .toString(),
      commentText: (json['comment_text'] ?? '').toString(),
      createdAt: (json['created_at'] ?? 'Baru saja').toString(),
    );
  }
}

/// Service REST API untuk menghubungkan Flutter Qcumber ke Backend PHP (mysqli)
/// Catatan URL:
/// - Override manual (mis. HP fisik / produksi): `--dart-define=API_BASE_URL=http://<IP_LAPTOP>/qcumber-api`
/// - Token opsional (bila API_TOKEN aktif di server): `--dart-define=API_TOKEN=<TOKEN>`
/// - Default otomatis: Android Emulator -> http://10.0.2.2/qcumber-api, Web/Desktop -> http://localhost/qcumber-api
class ApiService {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String _envApiToken = String.fromEnvironment('API_TOKEN');
  static String? _runtimeBaseUrl;
  static String? lastConnectionError;

  /// Mengubah URL server `qcumber-api` saat runtime (berguna untuk uji HP fisik via Wi-Fi / USB).
  static void setCustomBaseUrl(String? url) {
    final cleaned = (url ?? '').trim().replaceAll(RegExp(r'/+$'), '');
    _runtimeBaseUrl = cleaned.isEmpty ? null : cleaned;
  }

  static String get baseUrl {
    if (_runtimeBaseUrl != null && _runtimeBaseUrl!.isNotEmpty) {
      return _runtimeBaseUrl!;
    }
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl.replaceAll(RegExp(r'/+$'), '');
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2/qcumber-api';
    }
    return 'http://localhost/qcumber-api';
  }

  static Map<String, String> _authHeaders() {
    if (_envApiToken.isEmpty) return const {};
    return {'X-API-Token': _envApiToken};
  }

  /// Menyertakan header API token opsional serta Firebase ID Token (`X-Firebase-Auth`)
  /// secara aman & non-blocking untuk verifikasi kepemilikan UID di backend PHP.
  static Future<Map<String, String>> _mutationHeaders({
    Map<String, String>? extra,
  }) async {
    final headers = <String, String>{
      ..._authHeaders(),
      ...?extra,
    };
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final idToken = await user
            .getIdToken()
            .timeout(const Duration(seconds: 2), onTimeout: () => null);
        if (idToken != null && idToken.isNotEmpty) {
          headers['X-Firebase-Auth'] = idToken;
        }
      }
    } catch (_) {
      // Aman diabaikan bila Firebase belum terinisialisasi (mis. unit test)
    }
    return headers;
  }

  static const Duration _timeout = Duration(seconds: 8);

  /// Menyimpan UID pengguna aktif saat ini setelah login/sync
  static String currentUserUid = '';
  static String currentUserName = 'Pengguna Qcumber';
  static String currentUsername = '@pengguna';
  static String currentUserEmail = '';
  static String currentUserBio = '';
  static String currentUserPhotoUrl = '';

  /// 1. Sinkronisasi data user saat Login / Register (auth_sync.php)
  static Future<bool> syncUser({
    required String uid,
    required String name,
    required String username,
    required String email,
    String photoUrl = '',
    String bio = '',
    String fcmToken = '',
  }) async {
    try {
      final headers = await _mutationHeaders();
      final response = await http
          .post(
            Uri.parse('$baseUrl/auth_sync.php'),
            headers: headers,
            body: {
              'uid': uid,
              'name': name,
              'username': username,
              'email': email,
              'photo_url': photoUrl,
              'bio': bio,
              'fcm_token': fcmToken,
            },
          )
          .timeout(_timeout);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        if (data is Map && data['status'] == true) {
          currentUserUid = uid;
          currentUserName = name;
          currentUsername = username;
          currentUserEmail = email;
          if (photoUrl.isNotEmpty) currentUserPhotoUrl = photoUrl;
          if (bio.isNotEmpty) currentUserBio = bio;
          return true;
        }
      }
      return false;
    } catch (e) {
      debugPrint('ApiService.syncUser fallback (server offline): $e');
      return false;
    }
  }

  /// 1b. Sinkronisasi massal daftar user dari Firestore ke MySQL (users_sync_batch.php)
  static Future<bool> syncUsersBatch(List<Map<String, dynamic>> users) async {
    if (users.isEmpty) return true;
    try {
      final headers = await _mutationHeaders(
        extra: {'Content-Type': 'application/json'},
      );
      final response = await http
          .post(
            Uri.parse('$baseUrl/users_sync_batch.php'),
            headers: headers,
            body: jsonEncode({'users': users}),
          )
          .timeout(_timeout);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return data is Map && data['status'] == true;
      }
      return false;
    } catch (e) {
      debugPrint('ApiService.syncUsersBatch fallback (server offline): $e');
      return false;
    }
  }

  /// 1c. Mengambil daftar semua akun terdaftar dari MySQL (users_get.php)
  static Future<List<Map<String, dynamic>>?> fetchUsers({
    String query = '',
    int limit = 100,
  }) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/users_get.php?q=${Uri.encodeComponent(query.trim())}&limit=$limit',
      );
      final response = await http.get(uri).timeout(_timeout);
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> &&
            decoded['status'] == true &&
            decoded['data'] is List) {
          return List<Map<String, dynamic>>.from(decoded['data']);
        }
      }
      return null;
    } catch (e) {
      debugPrint('ApiService.fetchUsers fallback (server offline): $e');
      return null;
    }
  }

  /// 2. Mengambil daftar postingan feed dari MySQL (posts_get.php)
  static Future<List<Map<String, dynamic>>?> fetchPosts() async {
    try {
      final response = await http
          .get(
            Uri.parse(
              '$baseUrl/posts_get.php?current_uid=${Uri.encodeComponent(currentUserUid)}',
            ),
          )
          .timeout(_timeout);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> &&
            decoded['status'] == true &&
            decoded['data'] is List) {
          return List<Map<String, dynamic>>.from(decoded['data']);
        } else if (decoded is List) {
          return List<Map<String, dynamic>>.from(decoded);
        }
      }
      return null;
    } catch (e) {
      debugPrint('ApiService.fetchPosts fallback (server offline): $e');
      return null;
    }
  }

  /// 3. Membuat postingan baru ke MySQL (posts_create.php)
  static Future<bool> createPost({
    required String caption,
    required String imageUrl,
    String locationName = 'Jakarta, Indonesia',
    double? latitude,
    double? longitude,
    String? userUid,
  }) async {
    try {
      final headers = await _mutationHeaders();
      final response = await http
          .post(
            Uri.parse('$baseUrl/posts_create.php'),
            headers: headers,
            body: {
              'user_uid': userUid ?? currentUserUid,
              'caption': caption,
              'image_url': imageUrl,
              'location_name': locationName,
              if (latitude != null) 'latitude': latitude.toString(),
              if (longitude != null) 'longitude': longitude.toString(),
            },
          )
          .timeout(_timeout);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return data['status'] == true;
      }
      return false;
    } catch (e) {
      debugPrint('ApiService.createPost fallback (server offline): $e');
      return false;
    }
  }

  /// 4. Toggle Like pada postingan (like_toggle.php)
  static Future<bool?> toggleLike({
    required String postId,
    String? userUid,
  }) async {
    try {
      final headers = await _mutationHeaders();
      final response = await http
          .post(
            Uri.parse('$baseUrl/like_toggle.php'),
            headers: headers,
            body: {
              'post_id': postId,
              'user_uid': userUid ?? currentUserUid,
            },
          )
          .timeout(_timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == true) {
          final payload = data['data'];
          if (payload is Map && payload.containsKey('is_liked')) {
            return payload['is_liked'] as bool?;
          }
          return data['liked'] as bool?;
        }
      }
      return null;
    } catch (e) {
      debugPrint('ApiService.toggleLike fallback (server offline): $e');
      return null;
    }
  }

  /// 5. Mengambil daftar komentar postingan (comments_get.php)
  static Future<List<CommentItemData>?> fetchComments(String postId) async {
    try {
      final response = await http
          .get(
            Uri.parse(
              '$baseUrl/comments_get.php?post_id=${Uri.encodeComponent(postId)}',
            ),
          )
          .timeout(_timeout);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> &&
            decoded['status'] == true &&
            decoded['data'] is List) {
          return (decoded['data'] as List)
              .map((e) => CommentItemData.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
      }
      return null;
    } catch (e) {
      debugPrint('ApiService.fetchComments fallback (server offline): $e');
      return null;
    }
  }

  /// 6. Mengirim komentar baru ke MySQL (comments_create.php)
  static Future<bool> createComment({
    required String postId,
    required String commentText,
    String? userUid,
  }) async {
    try {
      final headers = await _mutationHeaders();
      final response = await http
          .post(
            Uri.parse('$baseUrl/comments_create.php'),
            headers: headers,
            body: {
              'post_id': postId,
              'user_uid': userUid ?? currentUserUid,
              'comment_text': commentText,
            },
          )
          .timeout(_timeout);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return data['status'] == true;
      }
      return false;
    } catch (e) {
      debugPrint('ApiService.createComment fallback (server offline): $e');
      return false;
    }
  }

  /// 7. Memperbarui profil pengguna di MySQL (user_update.php)
  /// Catatan: parameter opsional `email` & `alamat` dipertahankan agar pemanggil lama
  /// tetap kompatibel, namun tidak dikirim karena tabel `users` hanya memperbarui
  /// `name`, `username`, dan `bio` melalui endpoint ini.
  static Future<bool> updateProfile({
    required String name,
    required String username,
    required String bio,
    String? photoUrl,
    String? email,
    String? alamat,
    String? userUid,
  }) async {
    try {
      final headers = await _mutationHeaders();
      final cleanPhoto = (photoUrl ?? '').trim();
      final canSendPhoto =
          cleanPhoto.isNotEmpty && !cleanPhoto.startsWith('data:image/');
      final response = await http
          .post(
            Uri.parse('$baseUrl/user_update.php'),
            headers: headers,
            body: {
              'uid': userUid ?? currentUserUid,
              'name': name,
              'username': username,
              'bio': bio,
              if (canSendPhoto) 'photo_url': cleanPhoto,
            },
          )
          .timeout(_timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data['status'] == true) {
          currentUserName = name;
          currentUsername = username;
          currentUserBio = bio;
          return true;
        }
      }
      return false;
    } catch (e) {
      debugPrint('ApiService.updateProfile fallback (server offline): $e');
      return false;
    }
  }

  /// 8. Mengirim laporan masalah ke MySQL (report_create.php)
  static Future<bool> submitReport({
    required String category,
    required String description,
    String? userUid,
  }) async {
    try {
      final headers = await _mutationHeaders();
      final response = await http
          .post(
            Uri.parse('$baseUrl/report_create.php'),
            headers: headers,
            body: {
              'user_uid': userUid ?? currentUserUid,
              'category': category,
              'description': description,
            },
          )
          .timeout(_timeout);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return data['status'] == true;
      }
      return false;
    } catch (e) {
      debugPrint('ApiService.submitReport fallback (server offline): $e');
      return false;
    }
  }

  /// 9. Memperbarui atau mengosongkan fcm_token pengguna di MySQL (user_update.php)
  static Future<bool> updateFcmToken({
    required String uid,
    required String fcmToken,
  }) async {
    if (uid.trim().isEmpty) return false;
    try {
      final headers = await _mutationHeaders();
      final response = await http
          .post(
            Uri.parse('$baseUrl/user_update.php'),
            headers: headers,
            body: {
              'uid': uid.trim(),
              'fcm_token': fcmToken,
            },
          )
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data is Map && data['status'] == true;
      }
      return false;
    } catch (e) {
      debugPrint('ApiService.updateFcmToken fallback (server offline): $e');
      return false;
    }
  }

  /// 10. Mengirim push notification nyata via FCM HTTP v1 API di backend PHP (push_send.php)
  /// Bersifat non-blocking dan aman bila server offline / Service Account JSON belum tersedia.
  static Future<bool> sendPushNotification({
    required String targetUid,
    required String title,
    required String body,
    String type = 'fcm',
    String? targetId,
    String? actorUid,
    String? chatId,
    String? peerUid,
    String? postId,
  }) async {
    if (targetUid.trim().isEmpty) return false;
    try {
      final payload = <String, dynamic>{
        'target_uid': targetUid.trim(),
        'title': title,
        'body': body,
        'type': type,
        if (targetId != null && targetId.isNotEmpty) 'target_id': targetId,
        if (actorUid != null && actorUid.isNotEmpty) 'actor_uid': actorUid,
        if (chatId != null && chatId.isNotEmpty) 'chat_id': chatId,
        if (peerUid != null && peerUid.isNotEmpty) 'peer_uid': peerUid,
        if (postId != null && postId.isNotEmpty) 'post_id': postId,
      };
      final headers = await _mutationHeaders(
        extra: {'Content-Type': 'application/json'},
      );
      final response = await http
          .post(
            Uri.parse('$baseUrl/push_send.php'),
            headers: headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data is Map && data['status'] == true;
      }
      return false;
    } catch (e) {
      debugPrint('ApiService.sendPushNotification fallback (server offline): $e');
      return false;
    }
  }

  /// 11. Mengecek status kesiapan pengirim FCM HTTP v1 di server qcumber-api (index.php).
  /// Jika di Android fisik URL default `10.0.2.2` tidak terjangkau dan `adb reverse` aktif,
  /// otomatis mencoba fallback ke `http://127.0.0.1/qcumber-api`.
  static Future<bool?> checkBackendFcmReady() async {
    lastConnectionError = null;

    Future<bool?> probe(String targetBase) async {
      try {
        final response = await http
            .get(Uri.parse('$targetBase/index.php'))
            .timeout(const Duration(seconds: 4));
        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['data'] is Map) {
            lastConnectionError = null;
            return decoded['data']['fcm_ready'] == true;
          }
          lastConnectionError = 'Respons bukan JSON qcumber-api.';
          return null;
        }
        lastConnectionError = 'HTTP ${response.statusCode} (pastikan URL berakhiran /qcumber-api)';
        return null;
      } catch (e) {
        lastConnectionError = 'Gagal terhubung: $e';
        return null;
      }
    }

    final primary = await probe(baseUrl);
    if (primary != null) return primary;

    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        _runtimeBaseUrl == null &&
        _envBaseUrl.isEmpty) {
      for (final usbReverseBase in const [
        'http://127.0.0.1:8080/qcumber-api',
        'http://127.0.0.1/qcumber-api',
      ]) {
        final usbResult = await probe(usbReverseBase);
        if (usbResult != null) {
          _runtimeBaseUrl = usbReverseBase;
          return usbResult;
        }
      }
    }

    return null;
  }

  /// 12. Menghapus postingan di MySQL (posts_delete.php)
  static Future<bool> deletePost({
    required String postId,
    String? userUid,
  }) async {
    if (int.tryParse(postId) == null) return false;
    try {
      final headers = await _mutationHeaders();
      final response = await http
          .post(
            Uri.parse('$baseUrl/posts_delete.php'),
            headers: headers,
            body: {
              'post_id': postId,
              'user_uid': userUid ?? currentUserUid,
            },
          )
          .timeout(_timeout);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data is Map && data['status'] == true;
      }
      return false;
    } catch (e) {
      debugPrint('ApiService.deletePost fallback (server offline): $e');
      return false;
    }
  }

  /// 13. Mengambil daftar stories aktif dari MySQL (stories_get.php)
  static Future<List<Map<String, dynamic>>?> fetchStories() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/stories_get.php'))
          .timeout(_timeout);
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> &&
            decoded['status'] == true &&
            decoded['data'] is List) {
          return List<Map<String, dynamic>>.from(decoded['data']);
        }
      }
      return null;
    } catch (e) {
      debugPrint('ApiService.fetchStories fallback (server offline): $e');
      return null;
    }
  }

  /// 14. Membuat story ("Slice") baru di MySQL (stories_create.php)
  static Future<bool> createStory({
    required String imagePath,
    String caption = '',
    String? userUid,
  }) async {
    final trimmed = imagePath.trim();
    final uid = (userUid ?? currentUserUid).trim();
    if (trimmed.isEmpty || uid.isEmpty) return false;

    try {
      final headers = await _mutationHeaders();
      final isRemoteOrAsset =
          trimmed.startsWith('http://') ||
          trimmed.startsWith('https://') ||
          trimmed.startsWith('assets/');

      if (!isRemoteOrAsset && !kIsWeb && !trimmed.startsWith('data:image/')) {
        final req = http.MultipartRequest(
          'POST',
          Uri.parse('$baseUrl/stories_create.php'),
        );
        req.headers.addAll(headers);
        req.fields['user_uid'] = uid;
        if (caption.trim().isNotEmpty) {
          req.fields['caption'] = caption.trim();
        }
        req.files.add(await http.MultipartFile.fromPath('image', trimmed));
        final streamed = await req.send().timeout(_timeout);
        return streamed.statusCode == 200 || streamed.statusCode == 201;
      }

      if (!isRemoteOrAsset) return false;

      final response = await http
          .post(
            Uri.parse('$baseUrl/stories_create.php'),
            headers: headers,
            body: {
              'user_uid': uid,
              'image_url': trimmed,
              if (caption.trim().isNotEmpty) 'caption': caption.trim(),
            },
          )
          .timeout(_timeout);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return data is Map && data['status'] == true;
      }
      return false;
    } catch (e) {
      debugPrint('ApiService.createStory fallback (server offline): $e');
      return false;
    }
  }
}
