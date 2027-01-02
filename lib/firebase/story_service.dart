import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/api_service.dart';
import 'notification_service.dart';
import 'post_service.dart';

/// Service Stories ("Slice") real-time 24 jam lintas perangkat via Cloud Firestore.
/// Tetap mengirim salinan non-blocking ke MySQL REST API (`ApiService`) bila server aktif.
class StoryService {
  static final StoryService instance = StoryService._internal();
  StoryService._internal();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;
  final Set<String> _deletingExpiredIds = <String>{};

  /// Menentukan waktu pembuatan story (prioritas `createdAt`, fallback `expiresAt - 24 jam`).
  static DateTime? resolveCreatedAt(Map<String, dynamic> data) {
    final rawCreated = data['createdAt'];
    if (rawCreated is Timestamp) {
      return rawCreated.toDate();
    }
    if (rawCreated is String) {
      final parsed = DateTime.tryParse(rawCreated);
      if (parsed != null) return parsed;
    }
    final expiry = resolveExpiry(data);
    if (expiry != null) {
      return expiry.subtract(const Duration(hours: 24));
    }
    return null;
  }

  /// Menentukan waktu kedaluwarsa story (prioritas `expiresAt`, fallback `createdAt + 24 jam`).
  static DateTime? resolveExpiry(Map<String, dynamic> data) {
    final rawExp = data['expiresAt'];
    if (rawExp is Timestamp) {
      return rawExp.toDate();
    }
    if (rawExp is String) {
      final parsed = DateTime.tryParse(rawExp);
      if (parsed != null) return parsed;
    }
    final rawCreated = data['createdAt'];
    if (rawCreated is Timestamp) {
      return rawCreated.toDate().add(const Duration(hours: 24));
    }
    if (rawCreated is String) {
      final parsed = DateTime.tryParse(rawCreated);
      if (parsed != null) return parsed.add(const Duration(hours: 24));
    }
    return null;
  }

  /// Menghapus otomatis dokumen story milik akun login yang sudah melewati 24 jam dari Firestore.
  Future<void> purgeExpiredOwnStories([
    List<QueryDocumentSnapshot<Map<String, dynamic>>>? candidateDocs,
  ]) async {
    User? user;
    try {
      user = _auth.currentUser;
    } catch (_) {
      return;
    }
    if (user == null) return;

    final now = DateTime.now();
    try {
      final docs = candidateDocs ??
          (await _db
                  .collection('stories')
                  .where('ownerUid', isEqualTo: user.uid)
                  .get())
              .docs;

      for (final doc in docs) {
        final data = doc.data();
        final ownerUid = (data['ownerUid'] ?? '').toString().trim();
        if (ownerUid != user.uid) continue;

        final expiry = resolveExpiry(data);
        if (expiry == null || expiry.isAfter(now)) continue;
        if (!_deletingExpiredIds.add(doc.id)) continue;

        unawaited(
          doc.reference.delete().catchError((_) {
            _deletingExpiredIds.remove(doc.id);
          }),
        );
      }
    } catch (_) {}
  }

  /// Stream seluruh story terbaru dari Cloud Firestore (`stories`).
  /// Story yang melewati 24 jam otomatis disaring dari tampilan dan dihapus dari Firestore.
  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> streamActiveStories() {
    return _db
        .collection('stories')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) {
      unawaited(purgeExpiredOwnStories(snap.docs));
      final now = DateTime.now();
      return snap.docs.where((doc) {
        final expiry = resolveExpiry(doc.data());
        return expiry == null || expiry.isAfter(now);
      }).toList();
    });
  }

  /// Membuat story baru di Cloud Firestore (masa aktif 24 jam) + sinkron non-blocking ke MySQL.
  Future<String> createStory({
    required String imagePath,
    String caption = '',
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Silakan login terlebih dahulu untuk membagikan cerita.');
    }

    final shareableImage = await PostService.prepareShareableImage(imagePath);
    final apiName = ApiService.currentUserName.trim();
    var authorName =
        (apiName.isNotEmpty && apiName != 'Pengguna Qcumber')
            ? apiName
            : ((user.displayName != null && user.displayName!.trim().isNotEmpty)
                ? user.displayName!.trim()
                : apiName);
    final apiAvatar = ApiService.currentUserPhotoUrl.trim();
    var authorAvatar = apiAvatar.isNotEmpty
        ? apiAvatar
        : (user.photoURL ?? '').trim();

    if (authorAvatar.isEmpty || authorName.isEmpty) {
      try {
        final userDoc = await _db.collection('users').doc(user.uid).get();
        final uData = userDoc.data();
        if (uData != null) {
          if (authorAvatar.isEmpty) {
            authorAvatar = (uData['photoUrl'] ?? '').toString().trim();
          }
          if (authorName.isEmpty) {
            authorName = (uData['name'] ?? '').toString().trim();
          }
        }
      } catch (_) {}
    }

    final docRef = _db.collection('stories').doc();
    final expiresAt = DateTime.now().add(const Duration(hours: 24));

    await docRef.set({
      'ownerUid': user.uid,
      'username': authorName,
      'userAvatarUrl': authorAvatar,
      'imageUrl': shareableImage,
      'caption': caption.trim(),
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(expiresAt),
    });

    unawaited(
      NotificationService.instance.recordActivity(
        title: 'Story baru dibagikan',
        body: caption.trim().isNotEmpty
            ? caption.trim()
            : 'Anda membagikan cerita baru.',
        type: 'post',
        targetId: docRef.id,
      ),
    );

    unawaited(
      ApiService.createStory(
        imagePath: shareableImage.startsWith('data:image/')
            ? imagePath
            : shareableImage,
        caption: caption,
        userUid: user.uid,
      ),
    );

    return docRef.id;
  }

  /// Menghapus satu dokumen story dari Cloud Firestore (khusus pemilik story).
  Future<void> deleteStory(String storyId) async {
    final user = _auth.currentUser;
    if (user == null || storyId.trim().isEmpty) return;

    await _db.collection('stories').doc(storyId.trim()).delete();
  }
}
