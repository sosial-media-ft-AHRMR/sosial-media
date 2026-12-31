# Qcumber Web Admin (`qcumber-admin`)

Dashboard Web Admin untuk aplikasi media sosial **Qcumber** (**Anggota 4 — Rani**), dibangun menggunakan **PHP `mysqli`** + **Bootstrap 5 (CDN)**.

---

## 1. Sumber Database (Single Source of Truth)

Web Admin ini terhubung langsung ke database `db_qcumber` yang dikelola oleh **Anggota 2** pada file SQL resmi:

- [`../qcumber-api/sql/db_qcumber.sql`](../qcumber-api/sql/db_qcumber.sql)

Pastikan Anda meng-import file `qcumber-api/sql/db_qcumber.sql` tersebut ke phpMyAdmin/MySQL sebelum menjalankan Web Admin agar seluruh tabel (`users`, `posts`, `comments`, `likes`, `reports`, `stories`) beserta relasi *Foreign Key* dan data contoh tersedia lengkap.

---

## 2. Cara Menjalankan di Lokal (XAMPP)

1. Salin folder `qcumber-admin/` ke direktori `C:\xampp\htdocs\qcumber-admin\`.
2. Buka **XAMPP Control Panel**, lalu jalankan **Apache** dan **MySQL**.
3. Buka `http://localhost/phpmyadmin`, lalu import file `qcumber-api/sql/db_qcumber.sql`.
4. Buka browser dan akses:
   ```text
   http://localhost/qcumber-admin/
   ```
5. Masuk menggunakan akun demo lokal:
   - **Username:** `admin`
   - **Password:** `admin123`

---

## 3. Catatan Keamanan & Hosting (Environment Variable)

Pada [config/koneksi.php](config/koneksi.php), kredensial bawaan `admin` / `admin123` disediakan **hanya sebagai fallback untuk demo lokal XAMPP**.

Jika aplikasi di-hosting atau dijalankan di server produksi, atur *environment variable* pada web server (Apache `SetEnv`, `.htaccess`, Nginx, atau panel hosting) agar tidak menggunakan kredensial *hardcoded*:

- `QCUMBER_ADMIN_USER` — username admin produksi
- `QCUMBER_ADMIN_PASS` — password admin produksi yang kuat
- `QCUMBER_DB_HOST`, `QCUMBER_DB_USER`, `QCUMBER_DB_PASS`, `QCUMBER_DB_NAME` — konfigurasi koneksi database MySQL

---

## 4. Fitur Utama

- **Login & Proteksi Sesi (`login.php`, `logout.php`)**: Autentikasi admin berbasis PHP `$_SESSION` dan token CSRF.
- **Dashboard Ringkasan (`index.php`)**: Menampilkan 4 kartu statistik `COUNT(*)` (*Total Pengguna*, *Total Postingan*, *Total Like / Komentar*, *Total Laporan Masuk*).
- **Data Users (`users.php`)**: Daftar pengguna (`uid`, `nama`, `username`, `email`, `tanggal daftar`) lengkap dengan pencarian.
- **Data Postingan (`posts.php`)**: Daftar postingan beserta pratinjau gambar, modal detail lengkap (termasuk daftar akun penyuka & isi komentar), dan aksi **Hapus** (`mysqli_prepare`).
- **Laporan Masalah (`reports.php`)**: Daftar laporan masalah beserta filter dan pembaruan status (`Pending`, `Diproses`, `Selesai`) menggunakan `mysqli_prepare`.
- **Pusat Notifikasi (`notifications.php`)**: Ringkasan aktivitas terbaru (like, komentar, laporan, postingan, pengguna baru) dengan pelacakan status dibaca.
