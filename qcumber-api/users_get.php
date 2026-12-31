<?php
/**
 * GET /users_get.php?q=&limit=
 * Mengambil daftar pengguna terdaftar dari MySQL `users` untuk fitur Pencarian Teman di aplikasi.
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';

require_method(['GET']);

$query = nullable_string($_GET['q'] ?? null);
$limit = isset($_GET['limit']) ? (int)$_GET['limit'] : 100;
if ($limit < 1) {
    $limit = 100;
} elseif ($limit > 200) {
    $limit = 200;
}

if ($query !== null) {
    $sql = 'SELECT uid, name, username, email, photo_url, bio, created_at
            FROM users
            WHERE name LIKE ? OR username LIKE ? OR email LIKE ?
            ORDER BY created_at DESC
            LIMIT ?';
    $stmt = mysqli_prepare($conn, $sql);
    if (!$stmt) {
        server_error('users_get prepare search', mysqli_error($conn));
    }
    $like = '%' . $query . '%';
    mysqli_stmt_bind_param($stmt, 'sssi', $like, $like, $like, $limit);
} else {
    $sql = 'SELECT uid, name, username, email, photo_url, bio, created_at
            FROM users
            ORDER BY created_at DESC
            LIMIT ?';
    $stmt = mysqli_prepare($conn, $sql);
    if (!$stmt) {
        server_error('users_get prepare', mysqli_error($conn));
    }
    mysqli_stmt_bind_param($stmt, 'i', $limit);
}

mysqli_stmt_execute($stmt);
$result = mysqli_stmt_get_result($stmt);
$users = [];

while ($row = mysqli_fetch_assoc($result)) {
    $row['photo_url'] = resolve_media_url($row['photo_url']);
    $users[] = $row;
}

mysqli_stmt_close($stmt);

respond(true, 'Daftar user berhasil diambil.', $users);
