# Qcumber Web Admin (`qcumber-admin` — Laravel 9)

Dashboard Web Admin untuk aplikasi media sosial **Qcumber** (**Anggota 4 — Rani**), dibangun menggunakan framework **Laravel 9** + **MySQL (`db_qcumber`)** + **Bootstrap 5**.

---

## 1. Sumber Database (`db_qcumber`)

Web Admin ini terhubung langsung ke database MySQL `db_qcumber` yang sama dengan `qcumber-api`:

- [`../qcumber-api/sql/db_qcumber.sql`](../qcumber-api/sql/db_qcumber.sql)

Pastikan Anda meng-import file `qcumber-api/sql/db_qcumber.sql` ke phpMyAdmin/MySQL sebelum menjalankan Web Admin agar seluruh tabel (`users`, `posts`, `comments`, `likes`, `reports`, `stories`) tersedia lengkap.

---

## 2. Konfigurasi Lingkungan (`.env`)

Jika baru meng-clone dari GitHub:

```bash
cd qcumber-admin
composer install
cp .env.example .env
php artisan key:generate
```

Atur konfigurasi database dan kredensial admin di `.env`:

```env
DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=db_qcumber
DB_USERNAME=root
DB_PASSWORD=

QCUMBER_ADMIN_USER=admin
QCUMBER_ADMIN_PASS=admin123
```

---

## 3. Cara Menjalankan

### Opsi A — Artisan Server (Laravel)
```bash
cd qcumber-admin
php artisan serve
```
Lalu buka browser ke `http://127.0.0.1:8000` (atau `http://localhost:8000`).

### Opsi B — XAMPP Apache (`http://localhost/qcumber-admin/`)
1. Pastikan folder `qcumber-admin/` sudah disalin ke `C:\xampp\htdocs\qcumber-admin\`.
2. Jalankan **Apache** dan **MySQL** di XAMPP Control Panel.
3. Buka `http://localhost/qcumber-admin/`.

Akun default lokal:
- **Username:** `admin`
- **Password:** `admin123`

---

## 4. Fitur Utama

- **Autentikasi Admin (`AuthController`)**: Login & logout berbasis sesi Laravel + proteksi CSRF (`@csrf`) dan middleware `admin.auth`.
- **Dashboard Ringkasan (`DashboardController`)**: Menampilkan 4 kartu statistik `COUNT(*)` (*Total Pengguna*, *Total Postingan*, *Total Like / Komentar*, *Total Laporan Masuk*).
- **Data Users (`UserController`)**: Daftar pengguna terdaftar (`uid`, `nama`, `username`, `email`, `tanggal daftar`) lengkap dengan pencarian.
- **Data Postingan (`PostController`)**: Daftar postingan beserta pratinjau foto, modal detail lengkap (daftar penyuka & komentar), dan aksi **Hapus** dalam transaksi database (`DB::transaction`).
- **Laporan Masalah (`ReportController`)**: Daftar laporan masalah beserta filter status (`Pending`, `Diproses`, `Selesai`) dan pembaruan status.
- **Pusat Notifikasi (`NotificationController`)**: Ringkasan aktivitas terbaru (like, komentar, laporan, postingan, pengguna baru) lengkap dengan penandaan sudah dibaca.
