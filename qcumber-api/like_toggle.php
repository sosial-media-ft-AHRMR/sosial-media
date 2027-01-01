<?php
/**
 * POST /like_toggle.php
 * Menambah atau menghapus like pada postingan (toggle).
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';
require_once __DIR__ . '/config/fcm_helper.php';

require_method(['POST']);

$input = get_request_data();
$postId = isset($input['post_id']) ? (int)$input['post_id'] : 0;
$userUid = nullable_string($input['user_uid'] ?? null);

if ($postId <= 0 || $userUid === null) {
    respond(false, 'Field post_id dan user_uid wajib diisi.', null, 400);
}

require_uid_authorization($userUid);

$postCheck = prepare_or_fail($conn, 'SELECT id, user_uid, caption FROM posts WHERE id = ? LIMIT 1', 'like_toggle postCheck');
mysqli_stmt_bind_param($postCheck, 'i', $postId);
mysqli_stmt_execute($postCheck);
$postRow = mysqli_fetch_assoc(mysqli_stmt_get_result($postCheck));
if (!$postRow) {
    mysqli_stmt_close($postCheck);
    respond(false, 'Postingan tidak ditemukan.', null, 404);
}
mysqli_stmt_close($postCheck);

$userCheck = prepare_or_fail($conn, 'SELECT uid, name FROM users WHERE uid = ? LIMIT 1', 'like_toggle userCheck');
mysqli_stmt_bind_param($userCheck, 's', $userUid);
mysqli_stmt_execute($userCheck);
$actorRow = mysqli_fetch_assoc(mysqli_stmt_get_result($userCheck));
if (!$actorRow) {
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

$cntStmt = prepare_or_fail($conn, 'SELECT COUNT(*) AS like_count FROM likes WHERE post_id = ?', 'like_toggle count');
mysqli_stmt_bind_param($cntStmt, 'i', $postId);
mysqli_stmt_execute($cntStmt);
$cntRow = mysqli_fetch_assoc(mysqli_stmt_get_result($cntStmt));
mysqli_stmt_close($cntStmt);

if ($isLiked && !empty($postRow['user_uid']) && $postRow['user_uid'] !== $userUid) {
    $actorName = trim((string)($actorRow['name'] ?? 'Seseorang'));
    $caption = trim((string)($postRow['caption'] ?? ''));
    qcumber_send_fcm_to_user(
        $conn,
        (string)$postRow['user_uid'],
        $actorName . ' menyukai postingan Anda',
        $caption !== '' ? $caption : 'Menyukai postingan Anda.',
        [
            'type' => 'like',
            'targetId' => (string)$postId,
            'postId' => (string)$postId,
            'actorUid' => $userUid,
        ]
    );
}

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
