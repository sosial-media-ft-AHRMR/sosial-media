<?php
/**
 * POST /posts_create.php
 * Membuat postingan baru. Mendukung JSON body maupun multipart/form-data (upload file gambar).
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';

require_method(['POST']);

$input = get_request_data();

$userUid = nullable_string($input['user_uid'] ?? null);
$caption = nullable_string($input['caption'] ?? null);
$imageUrl = nullable_string($input['image_url'] ?? null);
$locationName = nullable_string($input['location_name'] ?? null);
$rawLat = $input['latitude'] ?? null;
$rawLng = $input['longitude'] ?? null;
$latitude = nullable_double($rawLat);
$longitude = nullable_double($rawLng);

if ($userUid === null) {
    respond(false, 'Field user_uid wajib diisi.', null, 400);
}

require_uid_authorization($userUid);

if (($rawLat !== null && trim((string)$rawLat) !== '' && $latitude === null) ||
    ($rawLng !== null && trim((string)$rawLng) !== '' && $longitude === null)) {
    respond(false, 'Nilai latitude dan longitude harus berupa angka valid.', null, 400);
}

if (($latitude === null) !== ($longitude === null)) {
    respond(false, 'Field latitude dan longitude harus dikirim berpasangan.', null, 400);
}

if (!is_safe_media_url($imageUrl)) {
    respond(false, 'Format image_url tidak valid.', null, 400);
}

if ($caption !== null && mb_strlen($caption) > 2200) {
    respond(false, 'Caption maksimal 2200 karakter.', null, 400);
}

if ($locationName !== null && mb_strlen($locationName) > 150) {
    respond(false, 'location_name maksimal 150 karakter.', null, 400);
}

if ($latitude !== null && (!is_finite($latitude) || $latitude < -90 || $latitude > 90)) {
    respond(false, 'Nilai latitude harus di antara -90 dan 90.', null, 400);
}

if ($longitude !== null && (!is_finite($longitude) || $longitude < -180 || $longitude > 180)) {
    respond(false, 'Nilai longitude harus di antara -180 dan 180.', null, 400);
}

$checkStmt = prepare_or_fail($conn, 'SELECT uid FROM users WHERE uid = ? LIMIT 1', 'posts_create check user');
mysqli_stmt_bind_param($checkStmt, 's', $userUid);
mysqli_stmt_execute($checkStmt);
mysqli_stmt_store_result($checkStmt);
if (mysqli_stmt_num_rows($checkStmt) === 0) {
    mysqli_stmt_close($checkStmt);
    respond(false, 'user_uid tidak ditemukan di tabel users. Lakukan auth_sync terlebih dahulu.', null, 404);
}
mysqli_stmt_close($checkStmt);

$upload = handle_image_upload('image', 'post');
if ($upload !== null) {
    if (!$upload['ok']) {
        respond(false, $upload['message'], null, 400);
    }
    $imageUrl = $upload['path'];
}

if ($caption === null && $imageUrl === null) {
    respond(false, 'Postingan minimal harus memiliki caption atau gambar.', null, 400);
}

$sql = 'INSERT INTO posts (user_uid, caption, image_url, location_name, latitude, longitude)
        VALUES (?, ?, ?, ?, ?, ?)';
$stmt = mysqli_prepare($conn, $sql);
if (!$stmt) {
    server_error('posts_create prepare', mysqli_error($conn));
}

mysqli_stmt_bind_param($stmt, 'ssssdd', $userUid, $caption, $imageUrl, $locationName, $latitude, $longitude);
if (!mysqli_stmt_execute($stmt)) {
    $err = mysqli_stmt_error($stmt);
    mysqli_stmt_close($stmt);
    server_error('posts_create execute', $err, 'Gagal menyimpan postingan.');
}

$postId = (int)mysqli_insert_id($conn);
mysqli_stmt_close($stmt);

$getSql = 'SELECT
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
             p.created_at
           FROM posts p
           INNER JOIN users u ON u.uid = p.user_uid
           WHERE p.id = ?
           LIMIT 1';

$getStmt = prepare_or_fail($conn, $getSql, 'posts_create fetch');
mysqli_stmt_bind_param($getStmt, 'i', $postId);
mysqli_stmt_execute($getStmt);
$row = mysqli_fetch_assoc(mysqli_stmt_get_result($getStmt));
mysqli_stmt_close($getStmt);

respond(true, 'Postingan berhasil dibuat.', [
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
    'like_count' => 0,
    'comment_count' => 0,
    'is_liked' => false,
    'created_at' => $row['created_at'],
], 201);
