import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../services/api_service.dart';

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
      try {
        final user = _auth.currentUser;
        if (user != null && user.uid == uid) {
          await user.updateDisplayName(name.trim());
        }
      } catch (_) {}
    }
  }

  /// Keluar / Logout
  Future<void> signOut() async {
    ApiService.currentUserUid = 'uid_alexumber';
    ApiService.currentUserName = 'Pengguna Qcumber';
    ApiService.currentUsername = 'Alexumber';
    ApiService.currentUserEmail = '';
    ApiService.currentUserPhotoUrl = '';
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    await _auth.signOut();
  }
}
