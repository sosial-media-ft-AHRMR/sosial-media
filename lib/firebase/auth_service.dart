import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../services/api_service.dart';
import 'notification_service.dart';

class AuthService {
  static final AuthService instance = AuthService._internal();
  AuthService._internal();

  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    serverClientId: kIsWeb
        ? null
        : '80824309554-lntonr03fkm6h1q4p0j7qt4f3jiudqf8.apps.googleusercontent.com',
  );

  User? get currentUser {
    try {
      return _auth.currentUser;
    } catch (_) {
      return null;
    }
  }
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Mendaftar dengan Email & Password dan menyimpan profil ke Firestore
  Future<UserCredential> registerWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    final userCredential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = userCredential.user;
    if (user != null) {
      await user.updateDisplayName(name.trim());

      final cleanName = name.trim();
      final defaultUsername = cleanName.replaceAll(RegExp(r'\s+'), '').toLowerCase();

      ApiService.currentUserUid = user.uid;
      ApiService.currentUserName = cleanName;
      ApiService.currentUsername = '@$defaultUsername';
      ApiService.currentUserEmail = email.trim();
      ApiService.currentUserPhotoUrl = '';

      try {
        // Simpan data profil pengguna ke koleksi 'users' di Firestore
        await _firestore.collection('users').doc(user.uid).set({
          'uid': user.uid,
          'name': cleanName,
          'username': '@$defaultUsername',
          'email': email.trim(),
          'photoUrl': '',
          'bio': 'Halo! Saya baru bergabung di Qcumber.',
          'followersCount': 0,
          'followingCount': 0,
          'createdAt': FieldValue.serverTimestamp(),
          'lastLogin': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }

    return userCredential;
  }

  /// Masuk dengan Email & Password
  Future<UserCredential> loginWithEmail({
    required String email,
    required String password,
  }) async {
    final userCredential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = userCredential.user;
    if (user != null) {
      final cleanName =
          (user.displayName != null && user.displayName!.trim().isNotEmpty)
              ? user.displayName!.trim()
              : email.split('@').first;
      final cleanEmail = user.email ?? email.trim();
      final defaultUsername =
          '@${cleanName.replaceAll(RegExp(r'\s+'), '').toLowerCase()}';

      ApiService.currentUserUid = user.uid;
      ApiService.currentUserName = cleanName;
      ApiService.currentUsername = defaultUsername;
      ApiService.currentUserEmail = cleanEmail;
      ApiService.currentUserPhotoUrl = user.photoURL ?? '';
      try {
        final docRef = _firestore.collection('users').doc(user.uid);
        final snapshot = await docRef.get();
        if (!snapshot.exists) {
          await docRef.set({
            'uid': user.uid,
            'name': cleanName,
            'username': defaultUsername,
            'email': cleanEmail,
            'photoUrl': user.photoURL ?? '',
            'bio': 'Halo! Saya bergabung di Qcumber.',
            'followersCount': 0,
            'followingCount': 0,
            'createdAt': FieldValue.serverTimestamp(),
            'lastLogin': FieldValue.serverTimestamp(),
          });
        } else {
          // Perbarui waktu login terakhir
          await docRef.set({
            'lastLogin': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      } catch (_) {}
    }

    return userCredential;
  }

  /// Masuk dengan Akun Google
  Future<UserCredential?> signInWithGoogle() async {
    final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
    if (googleUser == null) {
      // Pengguna membatalkan proses sign-in
      return null;
    }

    final GoogleSignInAuthentication googleAuth =
        await googleUser.authentication;

    final AuthCredential credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    final userCredential = await _auth.signInWithCredential(credential);
    final user = userCredential.user;

    if (user != null) {
      final displayName =
          user.displayName ?? googleUser.displayName ?? 'Pengguna Qcumber';
      final userEmail = user.email ?? googleUser.email;
      final photoUrl = user.photoURL ?? googleUser.photoUrl ?? '';
      final defaultUsername = userEmail.contains('@')
          ? '@${userEmail.split('@').first}'
          : '@${displayName.replaceAll(RegExp(r'\s+'), '').toLowerCase()}';

      ApiService.currentUserUid = user.uid;
      ApiService.currentUserName = displayName;
      ApiService.currentUsername = defaultUsername;
      ApiService.currentUserEmail = userEmail;
      ApiService.currentUserPhotoUrl = photoUrl;

      try {
        final docRef = _firestore.collection('users').doc(user.uid);
        final snapshot = await docRef.get();

        if (!snapshot.exists) {
          await docRef.set({
            'uid': user.uid,
            'name': displayName,
            'username': defaultUsername,
            'email': userEmail,
            'photoUrl': photoUrl,
            'bio': 'Halo! Saya baru bergabung di Qcumber.',
            'followersCount': 0,
            'followingCount': 0,
            'createdAt': FieldValue.serverTimestamp(),
            'lastLogin': FieldValue.serverTimestamp(),
          });
        } else {
          final existingData = snapshot.data();
          final existingEmail = existingData?['email']?.toString() ?? '';
          final fallbackEmail = user.email ?? googleUser.email;

          await docRef.set({
            if (existingEmail.isEmpty && fallbackEmail.isNotEmpty)
              'email': fallbackEmail,
            'lastLogin': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      } catch (_) {
        // Jangan batalkan login jika Firestore belum aktif/offline
      }
    }

    return userCredential;
  }

  /// Mengirim email reset password melalui Firebase Auth
  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  /// Stream profil pengguna real-time dari Cloud Firestore
  Stream<DocumentSnapshot<Map<String, dynamic>>> getUserProfileStream(String uid) {
    return _firestore.collection('users').doc(uid).snapshots();
  }

  /// Mengambil data profil pengguna satu kali
  Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      return doc.data();
    } catch (_) {
      return null;
    }
  }

  /// Memperbarui profil pengguna di Firestore
  Future<void> updateUserProfile({
    required String uid,
    String? name,
    String? username,
    String? bio,
    String? photoUrl,
    String? coverUrl,
  }) async {
    final data = <String, dynamic>{
      if (name != null) 'name': name.trim(),
      if (username != null) 'username': username.trim(),
      if (bio != null) 'bio': bio.trim(),
      if (photoUrl != null) 'photoUrl': photoUrl.trim(),
      if (coverUrl != null) 'coverUrl': coverUrl.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (data.isNotEmpty) {
      try {
        await _firestore.collection('users').doc(uid).set(data, SetOptions(merge: true));
      } catch (_) {}
    }

    if (name != null && name.trim().isNotEmpty) {
      ApiService.currentUserName = name.trim();
      try {
        final user = _auth.currentUser;
        if (user != null && user.uid == uid) {
          await user.updateDisplayName(name.trim());
        }
      } catch (_) {}
    }
    if (username != null && username.trim().isNotEmpty) {
      ApiService.currentUsername = username.trim();
    }
    if (photoUrl != null && photoUrl.trim().isNotEmpty) {
      ApiService.currentUserPhotoUrl = photoUrl.trim();
    }

    unawaited(
      syncAuthorContentInFirestore(
        uid: uid,
        name: name?.trim(),
        photoUrl: photoUrl?.trim(),
      ),
    );
  }

  /// Menyinkronkan perubahan nama & foto profil ke seluruh postingan & story milik [uid] di Firestore.
  Future<void> syncAuthorContentInFirestore({
    required String uid,
    String? name,
    String? photoUrl,
  }) async {
    final trimmedUid = uid.trim();
    final trimmedName = (name ?? '').trim();
    final trimmedAvatar = (photoUrl ?? '').trim();
    if (trimmedUid.isEmpty || (trimmedName.isEmpty && trimmedAvatar.isEmpty)) {
      return;
    }

    Future<void> syncCollection(String collectionName) async {
      try {
        final snap = await _firestore
            .collection(collectionName)
            .where('ownerUid', isEqualTo: trimmedUid)
            .get();
        if (snap.docs.isEmpty) return;

        final batch = _firestore.batch();
        var hasChanges = false;
        for (final doc in snap.docs) {
          final d = doc.data();
          final updates = <String, dynamic>{};
          if (trimmedName.isNotEmpty &&
              (d['username'] ?? '').toString().trim() != trimmedName) {
            updates['username'] = trimmedName;
          }
          if (trimmedAvatar.isNotEmpty &&
              (d['userAvatarUrl'] ?? '').toString().trim() != trimmedAvatar) {
            updates['userAvatarUrl'] = trimmedAvatar;
          }
          if (updates.isNotEmpty) {
            batch.update(doc.reference, updates);
            hasChanges = true;
          }
        }
        if (hasChanges) {
          await batch.commit();
        }
      } catch (_) {}
    }

    await Future.wait([
      syncCollection('posts'),
      syncCollection('stories'),
    ]);
  }

  /// Memulihkan state sesi lokal (`ApiService`) dari Firebase Auth & Firestore saat aplikasi dibuka kembali
  Future<void> restoreSessionProfile() async {
    final user = currentUser;
    if (user == null) return;

    final fallbackName =
        (user.displayName != null && user.displayName!.trim().isNotEmpty)
            ? user.displayName!.trim()
            : ((user.email ?? '').contains('@')
                ? user.email!.split('@').first
                : 'Pengguna Qcumber');
    final fallbackEmail = user.email ?? '';
    final fallbackUsername = fallbackEmail.contains('@')
        ? '@${fallbackEmail.split('@').first}'
        : '@${fallbackName.replaceAll(RegExp(r'\s+'), '').toLowerCase()}';

    ApiService.currentUserUid = user.uid;
    ApiService.currentUserName = fallbackName;
    ApiService.currentUsername = fallbackUsername;
    ApiService.currentUserEmail = fallbackEmail;
    ApiService.currentUserPhotoUrl = user.photoURL ?? '';

    try {
      final doc = await _firestore
          .collection('users')
          .doc(user.uid)
          .get()
          .timeout(const Duration(seconds: 2));
      final data = doc.data();
      if (data != null) {
        final name = (data['name'] ?? '').toString().trim();
        final username = (data['username'] ?? '').toString().trim();
        final email = (data['email'] ?? '').toString().trim();
        final photoUrl = (data['photoUrl'] ?? '').toString().trim();
        final bio = (data['bio'] ?? '').toString().trim();

        if (name.isNotEmpty) {
          ApiService.currentUserName = name;
          if ((user.displayName ?? '').trim() != name) {
            unawaited(user.updateDisplayName(name).catchError((_) {}));
          }
        }
        if (username.isNotEmpty) ApiService.currentUsername = username;
        if (email.isNotEmpty) ApiService.currentUserEmail = email;
        if (photoUrl.isNotEmpty) ApiService.currentUserPhotoUrl = photoUrl;
        if (bio.isNotEmpty) ApiService.currentUserBio = bio;

        if (name.isNotEmpty || photoUrl.isNotEmpty) {
          unawaited(
            syncAuthorContentInFirestore(
              uid: user.uid,
              name: name,
              photoUrl: photoUrl,
            ),
          );
        }
      }
    } catch (_) {}
  }

  /// Mengubah kata sandi akun Email/Password dengan re-autentikasi terlebih dahulu
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'Sesi login tidak ditemukan. Silakan masuk kembali.',
      );
    }

    final hasPasswordProvider =
        user.providerData.any((info) => info.providerId == 'password');
    final email = user.email?.trim() ?? '';
    if (!hasPasswordProvider || email.isEmpty) {
      throw FirebaseAuthException(
        code: 'operation-not-allowed',
        message:
            'Akun ini masuk melalui penyedia eksternal (mis. Google) sehingga kata sandi tidak diubah di sini.',
      );
    }

    final credential = EmailAuthProvider.credential(
      email: email,
      password: oldPassword,
    );
    await user.reauthenticateWithCredential(credential);
    await user.updatePassword(newPassword);
  }

  /// Memperbarui info kontak (nomor telepon di Firestore & verifikasi email baru via Firebase Auth)
  Future<bool> updateContactInfo({
    String? newEmail,
    String? newPhone,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return false;

    bool emailVerificationSent = false;
    final trimmedEmail = newEmail?.trim() ?? '';
    final trimmedPhone = newPhone?.trim() ?? '';

    if (trimmedEmail.isNotEmpty && trimmedEmail != (user.email ?? '').trim()) {
      await user.verifyBeforeUpdateEmail(trimmedEmail);
      emailVerificationSent = true;
    }

    final updates = <String, dynamic>{
      if (trimmedPhone.isNotEmpty) 'phone': trimmedPhone,
      if (trimmedEmail.isNotEmpty) 'pendingEmail': trimmedEmail,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (updates.isNotEmpty) {
      await _firestore
          .collection('users')
          .doc(user.uid)
          .set(updates, SetOptions(merge: true));
    }

    return emailVerificationSent;
  }

  /// Keluar / Logout
  Future<void> signOut() async {
    final currentUid = currentUser?.uid;
    if (currentUid != null && currentUid.isNotEmpty) {
      try {
        await _firestore.collection('users').doc(currentUid).set({
          'isOnline': false,
          'lastActiveAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (_) {}
    }
    await NotificationService.instance.clearTokenOnLogout(uid: currentUid);
    ApiService.currentUserUid = '';
    ApiService.currentUserName = 'Pengguna Qcumber';
    ApiService.currentUsername = '@pengguna';
    ApiService.currentUserEmail = '';
    ApiService.currentUserPhotoUrl = '';
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    await _auth.signOut();
  }
}
