<?php
/**
 * POST /auth_sync.php
 * Sinkronisasi data user dari Firebase Auth ke tabel MySQL `users`.
 * Aman dipanggil saat Register maupun Login tanpa menimpa field yang tidak dikirim.
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';

require_method(['POST']);

$input = get_request_data();

$uid = nullable_string($input['uid'] ?? null);
$email = nullable_string($input['email'] ?? null);
$rawName = nullable_string($input['name'] ?? null);
$rawUsername = nullable_string($input['username'] ?? null);
$photoUrl = nullable_string($input['photo_url'] ?? null);
$bio = nullable_string($input['bio'] ?? null);
$fcmToken = nullable_string($input['fcm_token'] ?? null);

if ($uid === null || $email === null) {
    respond(false, 'Field uid dan email wajib diisi.', null, 400);
}

if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
    respond(false, 'Format email tidak valid.', null, 400);
}

if (!is_safe_media_url($photoUrl)) {
    respond(false, 'Format photo_url tidak valid.', null, 400);
}

$emailPrefix = explode('@', $email)[0];
$insertUsername = $rawUsername !== null ? substr($rawUsername, 0, 50) : substr($emailPrefix, 0, 50);
$insertName = $rawName !== null ? substr($rawName, 0, 100) : $insertUsername;

$existsStmt = mysqli_prepare($conn, 'SELECT uid FROM users WHERE uid = ? LIMIT 1');
if (!$existsStmt) {
    server_error('auth_sync prepare exists', mysqli_error($conn));
}
mysqli_stmt_bind_param($existsStmt, 's', $uid);
mysqli_stmt_execute($existsStmt);
mysqli_stmt_store_result($existsStmt);
$alreadyExists = mysqli_stmt_num_rows($existsStmt) > 0;
mysqli_stmt_close($existsStmt);

if ($alreadyExists) {
    $sql = 'UPDATE users SET
              email = ?,
              name = COALESCE(?, name),
              username = COALESCE(?, username),
              photo_url = COALESCE(?, photo_url),
              bio = COALESCE(?, bio),
              fcm_token = COALESCE(?, fcm_token)
            WHERE uid = ?';
    $stmt = mysqli_prepare($conn, $sql);
    if (!$stmt) {
        server_error('auth_sync prepare update', mysqli_error($conn));
    }
    $updateName = $rawName !== null ? substr($rawName, 0, 100) : null;
    $updateUsername = $rawUsername !== null ? substr($rawUsername, 0, 50) : null;
    mysqli_stmt_bind_param($stmt, 'sssssss', $email, $updateName, $updateUsername, $photoUrl, $bio, $fcmToken, $uid);
} else {
    $sql = 'INSERT INTO users (uid, name, username, email, photo_url, bio, fcm_token)
            VALUES (?, ?, ?, ?, ?, ?, ?)';
    $stmt = mysqli_prepare($conn, $sql);
    if (!$stmt) {
        server_error('auth_sync prepare insert', mysqli_error($conn));
    }
    mysqli_stmt_bind_param($stmt, 'sssssss', $uid, $insertName, $insertUsername, $email, $photoUrl, $bio, $fcmToken);
}

if (!mysqli_stmt_execute($stmt)) {
    $err = mysqli_stmt_error($stmt);
    $errno = mysqli_stmt_errno($stmt);
    mysqli_stmt_close($stmt);
    if ($errno === 1062) {
        respond(false, 'Email sudah terdaftar pada akun lain.', null, 409);
    }
    server_error('auth_sync execute', $err, 'Gagal menyimpan data user.');
}
mysqli_stmt_close($stmt);

$getStmt = mysqli_prepare(
    $conn,
    'SELECT uid, name, username, email, photo_url, bio, created_at
     FROM users WHERE uid = ? LIMIT 1'
);
mysqli_stmt_bind_param($getStmt, 's', $uid);
mysqli_stmt_execute($getStmt);
$result = mysqli_stmt_get_result($getStmt);
$user = mysqli_fetch_assoc($result);
mysqli_stmt_close($getStmt);

if ($user) {
    $user['photo_url'] = resolve_media_url($user['photo_url']);
}

respond(
    true,
    $alreadyExists ? 'Data user berhasil diperbarui.' : 'User baru berhasil disinkronkan.',
    $user,
    $alreadyExists ? 200 : 201
);
