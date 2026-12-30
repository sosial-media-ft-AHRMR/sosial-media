# Qcumber - Aplikasi Media Sosial

Aplikasi media sosial berbasis Flutter dengan backend Firebase (Authentication, Cloud Firestore, Cloud Messaging).

## Akses Aplikasi

- **Web App (Firebase Hosting - Gratis / Spark Plan):** `https://qcumber-508fa.web.app`
- **Download Android APK (Utama - GitHub Releases):** `https://github.com/sosial-media-ft-AHRMR/sosial-media/releases/latest`
- **Download Android APK (Mirror - Google Drive):** *(Tambahkan link share Google Drive di sini & di `lib/widgets/apk_download_banner.dart`)*

---

## Panduan Build & Deploy Manual

### 1. Deploy Web App ke Firebase Hosting
```powershell
flutter build web --release
firebase deploy --only hosting
```

### 2. Build Android Release APK
Pastikan `android/key.properties` dan `android/app/upload-keystore.jks` tersedia di lokal:
```powershell
flutter build apk --release
```
Output APK berada di: `build/app/outputs/flutter-apk/app-release.apk`.
Upload file tersebut ke **GitHub Releases** (tag `v1.0.0`) dan **Google Drive**.
