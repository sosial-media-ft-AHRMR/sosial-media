<?php
/**
 * Health check & daftar endpoint REST API Qcumber
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';
require_once __DIR__ . '/config/fcm_helper.php';

$tables = ['users', 'posts', 'comments', 'likes', 'reports', 'stories'];
$counts = [];

foreach ($tables as $table) {
    $res = mysqli_query($conn, "SELECT COUNT(*) AS total FROM `$table`");
    if ($res) {
        $row = mysqli_fetch_assoc($res);
        $counts[$table] = (int)$row['total'];
        mysqli_free_result($res);
    } else {
        $counts[$table] = null;
    }
}

respond(true, 'Qcumber REST API (mysqli) berjalan normal.', [
    'service' => 'qcumber-api',
    'database' => $db_name,
    'fcm_ready' => qcumber_fcm_find_service_account() !== null,
    'counts' => $counts,
    'endpoints' => [
        'POST   /auth_sync.php'        => 'Simpan / perbarui user Firebase & fcm_token',
        'POST   /users_sync_batch.php' => 'Sinkronisasi massal daftar user terdaftar ke MySQL',
        'GET    /users_get.php'        => 'Ambil daftar seluruh user terdaftar (?q=&limit=)',
        'GET    /user_get.php?uid='    => 'Ambil detail profil user',
        'POST   /user_update.php'     => 'Perbarui profil user (nama, username, bio, photo_url)',
        'GET    /posts_get.php'       => 'Ambil daftar postingan (?user_uid=&current_uid=&limit=&offset=)',
        'POST   /posts_create.php'    => 'Buat postingan baru (JSON atau multipart image)',
        'POST   /posts_delete.php'    => 'Hapus postingan (post_id, user_uid)',
        'POST   /like_toggle.php'     => 'Toggle like/unlike postingan',
        'GET    /comments_get.php'    => 'Ambil komentar berdasarkan ?post_id=',
        'POST   /comments_create.php' => 'Tambah komentar baru pada postingan',
        'GET    /stories_get.php'     => 'Ambil stories aktif dikelompokkan per user',
        'POST   /stories_create.php'  => 'Tambah story baru (JSON atau multipart image)',
        'POST   /report_create.php'   => 'Kirim laporan masalah',
        'GET    /reports_get.php'     => 'Ambil daftar laporan (?status=&user_uid=)',
        'POST   /push_send.php'       => 'Kirim push notification FCM HTTP v1 API',
    ],
]);
