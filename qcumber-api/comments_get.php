<?php
/**
 * GET /comments_get.php?post_id=<id>
 * Mengambil seluruh komentar pada suatu postingan beserta profil pengirimnya.
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';

require_method(['GET']);

$postId = isset($_GET['post_id']) ? (int)$_GET['post_id'] : 0;
if ($postId <= 0) {
    respond(false, 'Parameter query post_id wajib diisi dengan angka valid.', null, 400);
}

$limit = isset($_GET['limit']) ? max(1, min(200, (int)$_GET['limit'])) : 100;
$offset = isset($_GET['offset']) ? max(0, (int)$_GET['offset']) : 0;

$sql = 'SELECT
          c.id,
          c.post_id,
          c.user_uid,
          u.name AS user_name,
          u.username,
          u.photo_url AS user_photo_url,
          c.comment_text,
          c.created_at
        FROM comments c
        INNER JOIN users u ON u.uid = c.user_uid
        WHERE c.post_id = ?
        ORDER BY c.created_at ASC, c.id ASC
        LIMIT ? OFFSET ?';

$stmt = prepare_or_fail($conn, $sql, 'comments_get prepare');

mysqli_stmt_bind_param($stmt, 'iii', $postId, $limit, $offset);
if (!mysqli_stmt_execute($stmt)) {
    $err = mysqli_stmt_error($stmt);
    mysqli_stmt_close($stmt);
    server_error('comments_get execute', $err, 'Gagal mengambil daftar komentar.');
}
$result = mysqli_stmt_get_result($stmt);

$comments = [];
while ($row = mysqli_fetch_assoc($result)) {
    $comments[] = [
        'id' => (int)$row['id'],
        'post_id' => (int)$row['post_id'],
        'user_uid' => $row['user_uid'],
        'user_name' => $row['user_name'],
        'username' => $row['username'],
        'user_photo_url' => resolve_media_url($row['user_photo_url']),
        'comment_text' => $row['comment_text'],
        'created_at' => $row['created_at'],
    ];
}
mysqli_stmt_close($stmt);

respond(true, 'Daftar komentar berhasil diambil.', $comments);
