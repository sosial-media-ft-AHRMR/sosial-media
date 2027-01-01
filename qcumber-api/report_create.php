<?php
/**
 * POST /report_create.php
 * Mengirim laporan masalah dari halaman Laporkan Masalah Flutter.
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';

require_method(['POST']);

$input = get_request_data();
$userUid = nullable_string($input['user_uid'] ?? null);
$category = nullable_string($input['category'] ?? null) ?? 'Lainnya';
$description = nullable_string($input['description'] ?? null);

if ($description === null) {
    respond(false, 'Field description wajib diisi.', null, 400);
}

if (mb_strlen($category) > 100) {
    respond(false, 'Kategori maksimal 100 karakter.', null, 400);
}

if (mb_strlen($description) > 2000) {
    respond(false, 'Deskripsi laporan maksimal 2000 karakter.', null, 400);
}

if ($userUid !== null) {
    require_uid_authorization($userUid);
    $userCheck = prepare_or_fail($conn, 'SELECT uid FROM users WHERE uid = ? LIMIT 1', 'report_create userCheck');
    mysqli_stmt_bind_param($userCheck, 's', $userUid);
    mysqli_stmt_execute($userCheck);
    mysqli_stmt_store_result($userCheck);
    if (mysqli_stmt_num_rows($userCheck) === 0) {
        $userUid = null;
    }
    mysqli_stmt_close($userCheck);
}

$sql = 'INSERT INTO reports (user_uid, category, description) VALUES (?, ?, ?)';
$stmt = mysqli_prepare($conn, $sql);
if (!$stmt) {
    server_error('report_create prepare', mysqli_error($conn));
}

mysqli_stmt_bind_param($stmt, 'sss', $userUid, $category, $description);
if (!mysqli_stmt_execute($stmt)) {
    $err = mysqli_stmt_error($stmt);
    mysqli_stmt_close($stmt);
    server_error('report_create execute', $err, 'Gagal menyimpan laporan.');
}

$reportId = (int)mysqli_insert_id($conn);
mysqli_stmt_close($stmt);

$getStmt = prepare_or_fail(
    $conn,
    'SELECT id, user_uid, category, description, status, created_at FROM reports WHERE id = ? LIMIT 1',
    'report_create get'
);
mysqli_stmt_bind_param($getStmt, 'i', $reportId);
mysqli_stmt_execute($getStmt);
$row = mysqli_fetch_assoc(mysqli_stmt_get_result($getStmt));
mysqli_stmt_close($getStmt);

respond(true, 'Laporan masalah berhasil dikirim.', [
    'id' => (int)$row['id'],
    'user_uid' => $row['user_uid'],
    'category' => $row['category'],
    'description' => $row['description'],
    'status' => $row['status'],
    'created_at' => $row['created_at'],
], 201);
