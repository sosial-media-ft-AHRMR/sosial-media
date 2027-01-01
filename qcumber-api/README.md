# Qcumber REST API (PHP + mysqli)

Backend REST API & Database MySQL untuk aplikasi sosial media **Qcumber (A Fresh Slice of Life)** — Tugas **Anggota 2 (Maulida)**.

## 1. Struktur Folder (`C:\xampp\htdocs\qcumber-api\`)

```text
qcumber-api/
├── config/
│   ├── koneksi.php        # Koneksi mysqli + header JSON & CORS
│   └── helpers.php        # Helper JSON response, parser JSON/form, upload gambar
├── sql/
│   └── db_qcumber.sql     # Skema 6 tabel + data awal (seed)
├── uploads/
│   ├── .gitkeep
│   └── .htaccess          # Blokir eksekusi script PHP di folder upload
├── postman/
│   └── qcumber-api.postman_collection.json
├── index.php              # Health check & ringkasan jumlah data
├── auth_sync.php          # POST: Simpan/update user Firebase + fcm_token
├── user_get.php           # GET : Detail profil user (?uid=)
├── user_update.php        # POST: Edit profil user (name, username, bio, photo/photo_url)
├── posts_get.php          # GET : Daftar postingan (?current_uid=&user_uid=&limit=&offset=)
├── posts_create.php       # POST: Buat postingan (JSON atau multipart image + lokasi Maps)
├── posts_delete.php       # POST/DELETE: Hapus postingan (post_id, wajib user_uid)
├── like_toggle.php        # POST: Toggle like/unlike postingan
├── comments_get.php       # GET : Ambil komentar postingan (?post_id=)
├── comments_create.php    # POST: Tambah komentar baru
├── stories_get.php        # GET : Ambil stories ("Slice") aktif dikelompokkan per user
├── stories_create.php     # POST: Tambah story baru (aktif 24 jam)
├── report_create.php      # POST: Kirim laporan masalah (status default 'Pending')
├── reports_get.php        # GET : Daftar laporan (?status=&user_uid=)
└── push_send.php          # POST: Kirim push notification FCM HTTP v1 API
```

## 2. Konfigurasi FCM HTTP v1 (Gratis Tanpa Blaze Plan)

1. Unduh Service Account JSON dari **Firebase Console -> Project Settings -> Service accounts -> Generate new private key**.
2. Simpan sebagai `qcumber-api/config/firebase-service-account.json` (file ini otomatis diabaikan Git lewat `.gitignore`).
3. Cek `GET /qcumber-api/index.php` untuk memastikan `"fcm_ready": true`.

## 3. Base URL

- **Browser / Postman di laptop**: `http://localhost/qcumber-api`
- **Android Emulator**: `http://10.0.2.2/qcumber-api`
- **HP Fisik (1 WiFi)**: `http://<IP_WIFI_LAPTOP>/qcumber-api`

## 4. Format Respons JSON Standar

```json
{
  "status": true,
  "message": "Pesan deskriptif",
  "data": {}
}
```
