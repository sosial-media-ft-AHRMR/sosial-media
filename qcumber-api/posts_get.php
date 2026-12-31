<?php
/**
 * GET /posts_get.php
 * Mengambil daftar postingan terbaru lengkap dengan info penulis,
 * jumlah like, jumlah komentar, dan status is_liked.
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';

require_method(['GET']);

$currentUid = nullable_string($_GET['current_uid'] ?? null) ?? '';
$filterUserUid = nullable_string($_GET['user_uid'] ?? null);
$limit = isset($_GET['limit']) ? (int)$_GET['limit'] : 50;
$offset = isset($_GET['offset']) ? (int)$_GET['offset'] : 0;

if ($limit < 1) {
    $limit = 50;
}
if ($limit > 100) {
    $limit = 100;
}
if ($offset < 0) {
    $offset = 0;
}

$sql = 'SELECT
          p.id,
          p.user_uid,
          u.name AS user_name,
          u.username,
          u.photo_url AS user_photo_url,
          p.caption,
          p.image_url,
          p.location_name,
          p.latitude,
          p.longitude,
          p.created_at,
          (SELECT COUNT(*) FROM likes l WHERE l.post_id = p.id) AS like_count,
          (SELECT COUNT(*) FROM comments c WHERE c.post_id = p.id) AS comment_count,
          EXISTS(
            SELECT 1 FROM likes l2 WHERE l2.post_id = p.id AND l2.user_uid = ?
          ) AS is_liked
        FROM posts p
        INNER JOIN users u ON u.uid = p.user_uid';

$types = 's';
$params = [$currentUid];

if ($filterUserUid !== null) {
    $sql .= ' WHERE p.user_uid = ?';
    $types .= 's';
    $params[] = $filterUserUid;
}

$sql .= ' ORDER BY p.created_at DESC, p.id DESC LIMIT ? OFFSET ?';
$types .= 'ii';
$params[] = $limit;
$params[] = $offset;

$stmt = mysqli_prepare($conn, $sql);
if (!$stmt) {
    respond(false, 'Gagal menyiapkan query postingan: ' . mysqli_error($conn), null, 500);
}

mysqli_stmt_bind_param($stmt, $types, ...$params);
if (!mysqli_stmt_execute($stmt)) {
    $err = mysqli_stmt_error($stmt);
    mysqli_stmt_close($stmt);
    respond(false, 'Gagal mengambil data postingan: ' . $err, null, 500);
}

$result = mysqli_stmt_get_result($stmt);
$posts = [];
while ($row = mysqli_fetch_assoc($result)) {
    $posts[] = [
        'id' => (int)$row['id'],
        'user_uid' => $row['user_uid'],
        'user_name' => $row['user_name'],
        'username' => $row['username'],
        'user_photo_url' => resolve_media_url($row['user_photo_url']),
        'caption' => $row['caption'],
        'image_url' => resolve_media_url($row['image_url']),
        'location_name' => $row['location_name'],
        'latitude' => $row['latitude'] !== null ? (float)$row['latitude'] : null,
        'longitude' => $row['longitude'] !== null ? (float)$row['longitude'] : null,
        'like_count' => (int)$row['like_count'],
        'comment_count' => (int)$row['comment_count'],
        'is_liked' => ((int)$row['is_liked']) === 1,
        'created_at' => $row['created_at'],
    ];
}
mysqli_stmt_close($stmt);

respond(true, 'Daftar postingan berhasil diambil.', $posts);
