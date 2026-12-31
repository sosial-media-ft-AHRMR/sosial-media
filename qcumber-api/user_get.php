<?php
/**
 * GET /user_get.php?uid=<uid>
 * Mengambil detail profil pengguna beserta total postingan dan total like diterima.
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';

require_method(['GET']);

$uid = nullable_string($_GET['uid'] ?? null);
$currentUid = nullable_string($_GET['current_uid'] ?? null);
if ($uid === null) {
    respond(false, 'Parameter query uid wajib diisi.', null, 400);
}

$sql = 'SELECT
          u.uid,
          u.name,
          u.username,
          u.email,
          u.photo_url,
          u.bio,
          u.created_at,
          (SELECT COUNT(*) FROM posts p WHERE p.user_uid = u.uid) AS posts_count,
          (SELECT COUNT(*) FROM likes l INNER JOIN posts p2 ON p2.id = l.post_id WHERE p2.user_uid = u.uid) AS total_likes_received
        FROM users u
        WHERE u.uid = ?
        LIMIT 1';

$stmt = mysqli_prepare($conn, $sql);
if (!$stmt) {
    server_error('user_get prepare', mysqli_error($conn));
}

mysqli_stmt_bind_param($stmt, 's', $uid);
mysqli_stmt_execute($stmt);
$result = mysqli_stmt_get_result($stmt);
$user = mysqli_fetch_assoc($result);
mysqli_stmt_close($stmt);

if (!$user) {
    respond(false, 'User tidak ditemukan.', null, 404);
}

// Sembunyikan email jika diakses oleh user lain
if ($currentUid === null || !hash_equals($uid, $currentUid)) {
    unset($user['email']);
}

$user['photo_url'] = resolve_media_url($user['photo_url']);
$user['posts_count'] = (int)$user['posts_count'];
$user['total_likes_received'] = (int)$user['total_likes_received'];

respond(true, 'Detail profil user berhasil diambil.', $user);
