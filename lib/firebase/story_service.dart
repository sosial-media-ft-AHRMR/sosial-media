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

  /// Stream seluruh story terbaru dari Cloud Firestore (`stories`).
  /// Filter kedaluwarsa (`expiresAt`) dilakukan di klien agar tidak butuh composite index manual.
  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> streamActiveStories() {
    return _db
        .collection('stories')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) {
      final now = DateTime.now();
      return snap.docs.where((doc) {
        final rawExp = doc.data()['expiresAt'];
        if (rawExp is Timestamp) {
          return rawExp.toDate().isAfter(now);
        }
        return true;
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
    final authorName =
        (user.displayName != null && user.displayName!.trim().isNotEmpty)
            ? user.displayName!.trim()
            : ApiService.currentUserName;
    final authorAvatar =
        (user.photoURL != null && user.photoURL!.trim().isNotEmpty)
            ? user.photoURL!.trim()
            : ApiService.currentUserPhotoUrl;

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
}
