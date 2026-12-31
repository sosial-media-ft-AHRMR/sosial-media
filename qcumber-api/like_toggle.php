<?php
/**
 * POST /like_toggle.php
 * Menambah atau menghapus like pada postingan (toggle).
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';

require_method(['POST']);

$input = get_request_data();
$postId = isset($input['post_id']) ? (int)$input['post_id'] : 0;
$userUid = nullable_string($input['user_uid'] ?? null);

if ($postId <= 0 || $userUid === null) {
    respond(false, 'Field post_id dan user_uid wajib diisi.', null, 400);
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

mysqli_begin_transaction($conn);

$checkStmt = mysqli_prepare($conn, 'SELECT id FROM likes WHERE post_id = ? AND user_uid = ? LIMIT 1 FOR UPDATE');
if (!$checkStmt) {
    mysqli_rollback($conn);
    server_error('like_toggle prepare check', mysqli_error($conn));
}
mysqli_stmt_bind_param($checkStmt, 'is', $postId, $userUid);
mysqli_stmt_execute($checkStmt);
$existing = mysqli_fetch_assoc(mysqli_stmt_get_result($checkStmt));
mysqli_stmt_close($checkStmt);

$isLiked = false;
if ($existing) {
    $delStmt = mysqli_prepare($conn, 'DELETE FROM likes WHERE post_id = ? AND user_uid = ?');
    mysqli_stmt_bind_param($delStmt, 'is', $postId, $userUid);
    if (!mysqli_stmt_execute($delStmt)) {
        $err = mysqli_stmt_error($delStmt);
        mysqli_stmt_close($delStmt);
        mysqli_rollback($conn);
        server_error('like_toggle delete', $err, 'Gagal membatalkan like.');
    }
    mysqli_stmt_close($delStmt);
    $isLiked = false;
} else {
    $insStmt = mysqli_prepare($conn, 'INSERT INTO likes (post_id, user_uid) VALUES (?, ?)');
    mysqli_stmt_bind_param($insStmt, 'is', $postId, $userUid);
    if (!mysqli_stmt_execute($insStmt)) {
        $errno = mysqli_stmt_errno($insStmt);
        $err = mysqli_stmt_error($insStmt);
        mysqli_stmt_close($insStmt);
        if ($errno === 1062) {
            // Race condition: sudah ter-insert oleh request paralel lain
            $isLiked = true;
        } else {
            mysqli_rollback($conn);
            server_error('like_toggle insert', $err, 'Gagal menambahkan like.');
        }
    } else {
        mysqli_stmt_close($insStmt);
        $isLiked = true;
    }
}

mysqli_commit($conn);

$cntStmt = mysqli_prepare($conn, 'SELECT COUNT(*) AS like_count FROM likes WHERE post_id = ?');
mysqli_stmt_bind_param($cntStmt, 'i', $postId);
mysqli_stmt_execute($cntStmt);
$cntRow = mysqli_fetch_assoc(mysqli_stmt_get_result($cntStmt));
mysqli_stmt_close($cntStmt);

respond(
    true,
    $isLiked ? 'Postingan disukai.' : 'Like dibatalkan.',
    [
        'post_id' => $postId,
        'user_uid' => $userUid,
        'is_liked' => $isLiked,
        'like_count' => (int)($cntRow['like_count'] ?? 0),
    ]
);
