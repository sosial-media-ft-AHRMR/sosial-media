<?php
/**
 * POST / DELETE /posts_delete.php
 * Menghapus postingan berdasarkan post_id (wajib validasi pemilik user_uid).
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';

require_method(['POST', 'DELETE']);

$input = get_request_data();
$postId = isset($input['post_id']) ? (int)$input['post_id'] : (isset($_GET['post_id']) ? (int)$_GET['post_id'] : 0);
$userUid = nullable_string($input['user_uid'] ?? ($_GET['user_uid'] ?? null));

if ($postId <= 0) {
    respond(false, 'Field post_id wajib diisi dengan angka valid.', null, 400);
}

if ($userUid === null) {
    respond(false, 'Field user_uid wajib diisi untuk memverifikasi pemilik postingan.', null, 400);
}

$checkStmt = mysqli_prepare($conn, 'SELECT id, user_uid, image_url FROM posts WHERE id = ? LIMIT 1');
mysqli_stmt_bind_param($checkStmt, 'i', $postId);
mysqli_stmt_execute($checkStmt);
$post = mysqli_fetch_assoc(mysqli_stmt_get_result($checkStmt));
mysqli_stmt_close($checkStmt);

if (!$post) {
    respond(false, 'Postingan tidak ditemukan.', null, 404);
}

if (!hash_equals((string)$post['user_uid'], $userUid)) {
    respond(false, 'Anda tidak memiliki izin menghapus postingan ini.', null, 403);
}

$delStmt = mysqli_prepare($conn, 'DELETE FROM posts WHERE id = ? AND user_uid = ?');
mysqli_stmt_bind_param($delStmt, 'is', $postId, $userUid);
if (!mysqli_stmt_execute($delStmt)) {
    $err = mysqli_stmt_error($delStmt);
    mysqli_stmt_close($delStmt);
    respond(false, 'Gagal menghapus postingan: ' . $err, null, 500);
}
$affected = mysqli_stmt_affected_rows($delStmt);
mysqli_stmt_close($delStmt);

if ($affected === 0) {
    respond(false, 'Postingan tidak dapat dihapus (sudah dihapus atau bukan milik Anda).', null, 403);
}

$imagePath = $post['image_url'] ?? '';
if (is_string($imagePath) && str_starts_with($imagePath, 'uploads/')) {
    $fullPath = __DIR__ . DIRECTORY_SEPARATOR . str_replace('/', DIRECTORY_SEPARATOR, $imagePath);
    if (is_file($fullPath)) {
        @unlink($fullPath);
    }
}

respond(true, 'Postingan berhasil dihapus.', ['deleted_post_id' => $postId]);
