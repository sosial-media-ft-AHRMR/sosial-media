<?php
/**
 * POST /comments_create.php
 * Menambahkan komentar baru pada suatu postingan.
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';

require_method(['POST']);

$input = get_request_data();
$postId = isset($input['post_id']) ? (int)$input['post_id'] : 0;
$userUid = nullable_string($input['user_uid'] ?? null);
$commentText = nullable_string($input['comment_text'] ?? null);

if ($postId <= 0 || $userUid === null || $commentText === null) {
    respond(false, 'Field post_id, user_uid, dan comment_text wajib diisi.', null, 400);
}

if (mb_strlen($commentText) > 1000) {
    respond(false, 'Komentar maksimal 1000 karakter.', null, 400);
}

$postCheck = mysqli_prepare($conn, 'SELECT id FROM posts WHERE id = ? LIMIT 1');
mysqli_stmt_bind_param($postCheck, 'i', $postId);
mysqli_stmt_execute($postCheck);
mysqli_stmt_store_result($postCheck);
if (mysqli_stmt_num_rows($postCheck) === 0) {
    mysqli_stmt_close($postCheck);
    respond(false, 'Postingan tidak ditemukan.', null, 404);
}
mysqli_stmt_close($postCheck);

$userCheck = mysqli_prepare($conn, 'SELECT uid FROM users WHERE uid = ? LIMIT 1');
mysqli_stmt_bind_param($userCheck, 's', $userUid);
mysqli_stmt_execute($userCheck);
mysqli_stmt_store_result($userCheck);
if (mysqli_stmt_num_rows($userCheck) === 0) {
    mysqli_stmt_close($userCheck);
    respond(false, 'user_uid tidak ditemukan di tabel users.', null, 404);
}
mysqli_stmt_close($userCheck);

$stmt = mysqli_prepare(
    $conn,
    'INSERT INTO comments (post_id, user_uid, comment_text) VALUES (?, ?, ?)'
);
if (!$stmt) {
    server_error('comments_create prepare', mysqli_error($conn));
}

mysqli_stmt_bind_param($stmt, 'iss', $postId, $userUid, $commentText);
if (!mysqli_stmt_execute($stmt)) {
    $err = mysqli_stmt_error($stmt);
    mysqli_stmt_close($stmt);
    server_error('comments_create execute', $err, 'Gagal menyimpan komentar.');
}

$commentId = (int)mysqli_insert_id($conn);
mysqli_stmt_close($stmt);

$getSql = 'SELECT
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
           WHERE c.id = ?
           LIMIT 1';

$getStmt = mysqli_prepare($conn, $getSql);
mysqli_stmt_bind_param($getStmt, 'i', $commentId);
mysqli_stmt_execute($getStmt);
$row = mysqli_fetch_assoc(mysqli_stmt_get_result($getStmt));
mysqli_stmt_close($getStmt);

respond(true, 'Komentar berhasil ditambahkan.', [
    'id' => (int)$row['id'],
    'post_id' => (int)$row['post_id'],
    'user_uid' => $row['user_uid'],
    'user_name' => $row['user_name'],
    'username' => $row['username'],
    'user_photo_url' => resolve_media_url($row['user_photo_url']),
    'comment_text' => $row['comment_text'],
    'created_at' => $row['created_at'],
], 201);
