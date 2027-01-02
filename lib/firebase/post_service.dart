import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../services/api_service.dart';
import 'notification_service.dart';

/// Model komentar real-time di Cloud Firestore (`posts/{postId}/comments/{commentId}`).
class FirestoreComment {
  final String id;
  final String userUid;
  final String username;
  final String userAvatarUrl;
  final String commentText;
  final DateTime createdAt;

  const FirestoreComment({
    required this.id,
    required this.userUid,
    required this.username,
    required this.userAvatarUrl,
    required this.commentText,
    required this.createdAt,
  });

  factory FirestoreComment.fromFirestore(
    String id,
    Map<String, dynamic> data,
  ) {
    DateTime createdAt = DateTime.now();
    final raw = data['createdAt'];
    if (raw is Timestamp) {
      createdAt = raw.toDate();
    }
    return FirestoreComment(
      id: id,
      userUid: (data['userUid'] ?? '').toString(),
      username: (data['username'] ?? 'Pengguna').toString(),
      userAvatarUrl: (data['userAvatarUrl'] ?? '').toString(),
      commentText: (data['commentText'] ?? '').toString(),
      createdAt: createdAt,
    );
  }
}

/// Service Postingan, Like, dan Komentar real-time lintas perangkat via Cloud Firestore.
/// Juga tetap mengirim salinan non-blocking ke MySQL REST API (`ApiService`) untuk Web Admin.
class PostService {
  static final PostService instance = PostService._internal();
  PostService._internal();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  /// Stream postingan terbaru dari Firestore (`posts`).
  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> streamPosts() {
    return _db
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) => snap.docs);
  }

  /// Stream postingan milik [ownerUid] (diurutkan terbaru di klien agar bebas composite index).
  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> streamUserPosts(
    String ownerUid,
  ) {
    return _db
        .collection('posts')
        .where('ownerUid', isEqualTo: ownerUid)
        .snapshots()
        .map((snap) {
      final docs = List<QueryDocumentSnapshot<Map<String, dynamic>>>.from(
        snap.docs,
      );
      docs.sort((a, b) {
        final ta = a.data()['createdAt'];
        final tb = b.data()['createdAt'];
        final da = ta is Timestamp ? ta.toDate() : DateTime(1970);
        final db = tb is Timestamp ? tb.toDate() : DateTime(1970);
        return db.compareTo(da);
      });
      return docs;
    });
  }

  /// Ambil ID postingan yang sudah disukai user secara paralel (hindari N+1 sekuensial).
  Future<Set<String>> fetchLikedPostIds(String uid, List<String> postIds) async {
    final liked = <String>{};
    if (uid.isEmpty || postIds.isEmpty) return liked;
    final checks = postIds.map((postId) async {
      try {
        final doc = await _db
            .collection('posts')
            .doc(postId)
            .collection('likes')
            .doc(uid)
            .get();
        return doc.exists ? postId : null;
      } catch (_) {
        return null;
      }
    });
    final results = await Future.wait(checks);
    for (final id in results) {
      if (id != null) liked.add(id);
    }
    return liked;
  }

  /// Ambil ID postingan yang sudah disimpan (bookmark) user secara paralel.
  Future<Set<String>> fetchSavedPostIds(String uid, List<String> postIds) async {
    final saved = <String>{};
    if (uid.isEmpty || postIds.isEmpty) return saved;
    final checks = postIds.map((postId) async {
      try {
        final doc = await _db
            .collection('posts')
            .doc(postId)
            .collection('saves')
            .doc(uid)
            .get();
        return doc.exists ? postId : null;
      } catch (_) {
        return null;
      }
    });
    final results = await Future.wait(checks);
    for (final id in results) {
      if (id != null) saved.add(id);
    }
    return saved;
  }

  /// Mengubah path gambar lokal menjadi data URI base64 agar tampil di semua perangkat teman
  /// tanpa memerlukan Firebase Storage berbayar atau localhost laptop masing-masing.
  static Future<String> prepareShareableImage(String rawPath) async {
    final trimmed = rawPath.trim();
    if (trimmed.isEmpty ||
        trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('assets/') ||
        trimmed.startsWith('data:image/')) {
      return trimmed;
    }

    if (kIsWeb) {
      throw StateError(
        'Format gambar lokal belum didukung di Web tanpa unggah Base64/Storage.',
      );
    }

    final file = File(trimmed);
    if (!await file.exists()) {
      throw StateError('File gambar tidak ditemukan di perangkat.');
    }
    final bytes = await file.readAsBytes();
    // Batas aman dokumen Firestore < 1 MB (sisakan ruang untuk field lain)
    if (bytes.length > 650 * 1024) {
      throw StateError(
        'Ukuran foto melebihi batas 650 KB. Silakan pilih foto lain yang lebih ringan.',
      );
    }
    final lower = trimmed.toLowerCase();
    final mime = lower.endsWith('.png') ? 'image/png' : 'image/jpeg';
    return 'data:$mime;base64,${base64Encode(bytes)}';
  }

  /// Membuat postingan baru di Cloud Firestore + sinkron opsional ke MySQL.
  Future<String> createPost({
    required String imagePath,
    required String caption,
    required String location,
    double? latitude,
    double? longitude,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Silakan login terlebih dahulu untuk membuat postingan.');
    }

    final shareableImage = await prepareShareableImage(imagePath);
    final apiName = ApiService.currentUserName.trim();
    final authorName =
        (apiName.isNotEmpty && apiName != 'Pengguna Qcumber')
            ? apiName
            : ((user.displayName != null && user.displayName!.trim().isNotEmpty)
                ? user.displayName!.trim()
                : apiName);
    final apiAvatar = ApiService.currentUserPhotoUrl.trim();
    final authorAvatar = apiAvatar.isNotEmpty
        ? apiAvatar
        : (user.photoURL ?? '').trim();

    final docRef = _db.collection('posts').doc();
    await docRef.set({
      'ownerUid': user.uid,
      'username': authorName,
      'userAvatarUrl': authorAvatar,
      'caption': caption,
      'imageUrl': shareableImage,
      'locationName': location,
      'latitude': ?latitude,
      'longitude': ?longitude,
      'likeCount': 0,
      'commentCount': 0,
      'shareCount': 0,
      'saveCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // Catat ke Aktivitas Saya (bukan Notifikasi)
    await NotificationService.instance.recordActivity(
      title: 'Postingan baru dibagikan',
      body: caption,
      type: 'post',
      targetId: docRef.id,
    );

    // Sinkron non-blocking ke MySQL API (untuk Web Admin)
    ApiService.createPost(
      caption: caption,
      imageUrl: shareableImage.startsWith('data:image/') ? '' : shareableImage,
      locationName: location,
      latitude: latitude,
      longitude: longitude,
      userUid: user.uid,
    );

    return docRef.id;
  }

  /// Memperbarui caption, lokasi, dan pengaturan bagikan/komentar pada postingan milik sendiri.
  Future<void> updatePost({
    required String postId,
    required String caption,
    required String location,
    double? latitude,
    double? longitude,
    required bool disableShare,
    required bool disableComments,
  }) async {
    await _db.collection('posts').doc(postId).update({
      'caption': caption,
      'locationName': location,
      'latitude': latitude ?? FieldValue.delete(),
      'longitude': longitude ?? FieldValue.delete(),
      'disableShare': disableShare,
      'disableComments': disableComments,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Menghapus postingan milik sendiri di Firestore + sinkron non-blocking ke MySQL.
  Future<void> deletePost(String postId) async {
    await _db.collection('posts').doc(postId).delete();
    unawaited(ApiService.deletePost(postId: postId, userUid: _auth.currentUser?.uid));
  }

  /// Toggle like secara atomik di Firestore + kirim notif ke pemilik post (jika bukan diri sendiri).
  Future<bool> toggleLike({
    required String postId,
    required String? ownerUid,
    required String postCaption,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return false;

    final postRef = _db.collection('posts').doc(postId);
    final likeRef = postRef.collection('likes').doc(user.uid);

    final isNowLiked = await _db.runTransaction<bool>((tx) async {
      final postSnap = await tx.get(postRef);
      if (!postSnap.exists) return false;

      final likeSnap = await tx.get(likeRef);
      final currentLikes =
          ((postSnap.data()?['likeCount'] as num?) ?? 0).toInt();

      if (likeSnap.exists) {
        tx.delete(likeRef);
        tx.update(postRef, {
          'likeCount': currentLikes > 0 ? currentLikes - 1 : 0,
        });
        return false;
      } else {
        tx.set(likeRef, {
          'uid': user.uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
        tx.update(postRef, {'likeCount': currentLikes + 1});
        return true;
      }
    });

    final actorName =
        (user.displayName != null && user.displayName!.trim().isNotEmpty)
            ? user.displayName!.trim()
            : 'Seseorang';

    if (isNowLiked) {
      await NotificationService.instance.recordActivity(
        title: 'Anda menyukai postingan',
        body: postCaption,
        type: 'like',
        targetId: postId,
      );
      await NotificationService.instance.sendNotificationToUser(
        targetUid: ownerUid,
        title: '$actorName menyukai postingan Anda',
        body: postCaption,
        type: 'like',
        targetId: postId,
      );
    }

    return isNowLiked;
  }

  /// Toggle simpan (bookmark) secara atomik di Firestore (fallback aman bila rules belum dideploy).
  Future<bool?> toggleSave({required String postId}) async {
    User? user;
    try {
      user = _auth.currentUser;
    } catch (_) {
      return null;
    }
    if (user == null || postId.trim().isEmpty) return null;

    final postRef = _db.collection('posts').doc(postId.trim());
    final saveRef = postRef.collection('saves').doc(user.uid);

    try {
      return await _db.runTransaction<bool>((tx) async {
        final postSnap = await tx.get(postRef);
        if (!postSnap.exists) return false;

        final saveSnap = await tx.get(saveRef);
        final currentSaves =
            ((postSnap.data()?['saveCount'] as num?) ?? 0).toInt();

        if (saveSnap.exists) {
          tx.delete(saveRef);
          tx.update(postRef, {
            'saveCount': currentSaves > 0 ? currentSaves - 1 : 0,
          });
          return false;
        } else {
          tx.set(saveRef, {
            'uid': user!.uid,
            'createdAt': FieldValue.serverTimestamp(),
          });
          tx.update(postRef, {'saveCount': currentSaves + 1});
          return true;
        }
      });
    } catch (_) {
      return null;
    }
  }

  /// Tambah jumlah bagikan (shareCount) di Firestore secara non-blocking.
  Future<void> incrementShareCount({required String postId}) async {
    if (postId.trim().isEmpty) return;
    try {
      await _db.collection('posts').doc(postId.trim()).update({
        'shareCount': FieldValue.increment(1),
      });
    } catch (_) {}
  }

  /// Stream komentar real-time untuk sebuah postingan Firestore.
  Stream<List<FirestoreComment>> streamComments(String postId) {
    return _db
        .collection('posts')
        .doc(postId)
        .collection('comments')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => FirestoreComment.fromFirestore(d.id, d.data()))
            .toList());
  }

  /// Tambah komentar di Firestore + kirim notif ke pemilik post.
  Future<void> addComment({
    required String postId,
    required String? ownerUid,
    required String commentText,
  }) async {
    final user = _auth.currentUser;
    if (user == null || commentText.trim().isEmpty) return;

    final actorName =
        (user.displayName != null && user.displayName!.trim().isNotEmpty)
            ? user.displayName!.trim()
            : ApiService.currentUserName;
    final actorAvatar =
        (user.photoURL != null && user.photoURL!.trim().isNotEmpty)
            ? user.photoURL!.trim()
            : ApiService.currentUserPhotoUrl;

    final postRef = _db.collection('posts').doc(postId);
    final commentRef = postRef.collection('comments').doc();

    final batch = _db.batch();
    batch.set(commentRef, {
      'userUid': user.uid,
      'username': actorName,
      'userAvatarUrl': actorAvatar,
      'commentText': commentText.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(postRef, {'commentCount': FieldValue.increment(1)});
    await batch.commit();

    await NotificationService.instance.recordActivity(
      title: 'Komentar baru terkirim',
      body: commentText.trim(),
      type: 'comment',
      targetId: postId,
    );

    await NotificationService.instance.sendNotificationToUser(
      targetUid: ownerUid,
      title: '$actorName mengomentari postingan Anda',
      body: commentText.trim(),
      type: 'comment',
      targetId: postId,
    );
  }
}
