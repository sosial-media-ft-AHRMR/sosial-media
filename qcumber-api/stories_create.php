<?php
/**
 * POST /stories_create.php
 * Membuat story ("Slice") baru dengan masa aktif 24 jam.
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';

require_method(['POST']);

purge_expired_stories($conn);

$input = get_request_data();
$userUid = nullable_string($input['user_uid'] ?? null);
$imageUrl = nullable_string($input['image_url'] ?? null);
$caption = nullable_string($input['caption'] ?? null);

if ($userUid === null) {
    respond(false, 'Field user_uid wajib diisi.', null, 400);
}

require_uid_authorization($userUid);

if (!is_safe_media_url($imageUrl)) {
    respond(false, 'Format image_url tidak valid.', null, 400);
}

if ($caption !== null && mb_strlen($caption) > 500) {
    respond(false, 'Caption story maksimal 500 karakter.', null, 400);
}

$userCheck = prepare_or_fail($conn, 'SELECT uid FROM users WHERE uid = ? LIMIT 1', 'stories_create userCheck');
mysqli_stmt_bind_param($userCheck, 's', $userUid);
mysqli_stmt_execute($userCheck);
mysqli_stmt_store_result($userCheck);
if (mysqli_stmt_num_rows($userCheck) === 0) {
    mysqli_stmt_close($userCheck);
    respond(false, 'user_uid tidak ditemukan di tabel users.', null, 404);
}
mysqli_stmt_close($userCheck);

$upload = handle_image_upload('image', 'story');
if ($upload !== null) {
    if (!$upload['ok']) {
        respond(false, $upload['message'], null, 400);
    }
    $imageUrl = $upload['path'];
}

if ($imageUrl === null) {
    respond(false, 'Story wajib menyertakan file image atau image_url.', null, 400);
}

$sql = 'INSERT INTO stories (user_uid, image_url, caption, expires_at)
        VALUES (?, ?, ?, DATE_ADD(NOW(), INTERVAL 24 HOUR))';
$stmt = mysqli_prepare($conn, $sql);
if (!$stmt) {
    server_error('stories_create prepare', mysqli_error($conn));
}

mysqli_stmt_bind_param($stmt, 'sss', $userUid, $imageUrl, $caption);
if (!mysqli_stmt_execute($stmt)) {
    $err = mysqli_stmt_error($stmt);
    mysqli_stmt_close($stmt);
    server_error('stories_create execute', $err, 'Gagal menyimpan story.');
}

$storyId = (int)mysqli_insert_id($conn);
mysqli_stmt_close($stmt);

$getStmt = prepare_or_fail(
    $conn,
    'SELECT s.id, s.user_uid, u.username, u.photo_url AS user_photo_url, s.image_url, s.caption, s.created_at, s.expires_at
     FROM stories s
     INNER JOIN users u ON u.uid = s.user_uid
     WHERE s.id = ? LIMIT 1',
    'stories_create get'
);
mysqli_stmt_bind_param($getStmt, 'i', $storyId);
mysqli_stmt_execute($getStmt);
$row = mysqli_fetch_assoc(mysqli_stmt_get_result($getStmt));
mysqli_stmt_close($getStmt);

respond(true, 'Story berhasil ditambahkan.', [
    'id' => (int)$row['id'],
    'user_uid' => $row['user_uid'],
    'username' => $row['username'],
    'user_photo_url' => resolve_media_url($row['user_photo_url']),
    'image_url' => resolve_media_url($row['image_url']),
    'caption' => $row['caption'],
    'created_at' => $row['created_at'],
    'expires_at' => $row['expires_at'],
], 201);
