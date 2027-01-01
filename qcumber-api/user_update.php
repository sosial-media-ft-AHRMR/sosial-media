<?php
/**
 * POST / PUT /user_update.php
 * Memperbarui profil pengguna (untuk halaman Edit Profil di Flutter).
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';

require_method(['POST', 'PUT']);

$input = get_request_data();
$uid = nullable_string($input['uid'] ?? null);

if ($uid === null) {
    respond(false, 'Field uid wajib diisi.', null, 400);
}

require_uid_authorization($uid);

$checkStmt = prepare_or_fail($conn, 'SELECT uid, photo_url FROM users WHERE uid = ? LIMIT 1', 'user_update check');
mysqli_stmt_bind_param($checkStmt, 's', $uid);
mysqli_stmt_execute($checkStmt);
$existingUser = mysqli_fetch_assoc(mysqli_stmt_get_result($checkStmt));
mysqli_stmt_close($checkStmt);
if (!$existingUser) {
    respond(false, 'User tidak ditemukan. Lakukan auth_sync terlebih dahulu.', null, 404);
}
$oldPhotoPath = $existingUser['photo_url'] ?? null;

$fields = [];
$types = '';
$params = [];

if (array_key_exists('name', $input)) {
    $name = nullable_string($input['name']);
    if ($name !== null) {
        $fields[] = 'name = ?';
        $types .= 's';
        $params[] = substr($name, 0, 100);
    }
}

if (array_key_exists('username', $input)) {
    $username = nullable_string($input['username']);
    if ($username !== null) {
        $fields[] = 'username = ?';
        $types .= 's';
        $params[] = substr($username, 0, 50);
    }
}

if (array_key_exists('bio', $input)) {
    $fields[] = 'bio = ?';
    $types .= 's';
    $params[] = nullable_string($input['bio']);
}

if (array_key_exists('fcm_token', $input) && has_table_column($conn, 'users', 'fcm_token')) {
    $fields[] = 'fcm_token = ?';
    $types .= 's';
    $params[] = nullable_string($input['fcm_token']);
}

$newPhotoPath = null;
$upload = handle_image_upload('photo', 'avatar');
if ($upload !== null) {
    if (!$upload['ok']) {
        respond(false, $upload['message'], null, 400);
    }
    $newPhotoPath = $upload['path'];
    $fields[] = 'photo_url = ?';
    $types .= 's';
    $params[] = $newPhotoPath;
} elseif (array_key_exists('photo_url', $input)) {
    $candidatePhoto = nullable_string($input['photo_url']);
    if (!is_safe_media_url($candidatePhoto)) {
        respond(false, 'Format photo_url tidak valid.', null, 400);
    }
    $newPhotoPath = $candidatePhoto;
    $fields[] = 'photo_url = ?';
    $types .= 's';
    $params[] = $newPhotoPath;
}

if (empty($fields)) {
    if (array_key_exists('fcm_token', $input)) {
        respond(true, 'Kolom fcm_token belum tersedia di tabel users; pembaruan dilewati.', $existingUser);
    }
    respond(false, 'Tidak ada field profil yang diperbarui.', null, 400);
}

$types .= 's';
$params[] = $uid;

$sql = 'UPDATE users SET ' . implode(', ', $fields) . ' WHERE uid = ?';
$stmt = mysqli_prepare($conn, $sql);
if (!$stmt) {
    server_error('user_update prepare', mysqli_error($conn));
}

mysqli_stmt_bind_param($stmt, $types, ...$params);
if (!mysqli_stmt_execute($stmt)) {
    $err = mysqli_stmt_error($stmt);
    mysqli_stmt_close($stmt);
    server_error('user_update execute', $err, 'Gagal memperbarui profil user.');
}
mysqli_stmt_close($stmt);

// Hapus file avatar lama lokal jika berhasil diganti dengan path baru
if ($newPhotoPath !== null && $oldPhotoPath !== null && $oldPhotoPath !== $newPhotoPath) {
    delete_local_upload($oldPhotoPath);
}

$getStmt = prepare_or_fail(
    $conn,
    'SELECT uid, name, username, email, photo_url, bio, created_at
     FROM users WHERE uid = ? LIMIT 1',
    'user_update get'
);
mysqli_stmt_bind_param($getStmt, 's', $uid);
mysqli_stmt_execute($getStmt);
$user = mysqli_fetch_assoc(mysqli_stmt_get_result($getStmt));
mysqli_stmt_close($getStmt);

if ($user) {
    $user['photo_url'] = resolve_media_url($user['photo_url']);
}

respond(true, 'Profil user berhasil diperbarui.', $user);
