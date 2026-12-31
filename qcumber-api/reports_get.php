<?php
/**
 * GET /reports_get.php
 * Mengambil daftar laporan masalah (filter opsional ?status=&user_uid=).
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';

require_method(['GET']);

$status = nullable_string($_GET['status'] ?? null);
$userUid = nullable_string($_GET['user_uid'] ?? null);

$allowedStatuses = ['Pending', 'Diproses', 'Selesai'];
if ($status !== null && !in_array($status, $allowedStatuses, true)) {
    respond(false, 'Nilai status tidak valid. Gunakan: Pending, Diproses, atau Selesai.', null, 400);
}

$sql = 'SELECT
          r.id,
          r.user_uid,
          u.username,
          u.email,
          r.category,
          r.description,
          r.status,
          r.created_at
        FROM reports r
        LEFT JOIN users u ON u.uid = r.user_uid';

$conditions = [];
$types = '';
$params = [];

if ($status !== null) {
    $conditions[] = 'r.status = ?';
    $types .= 's';
    $params[] = $status;
}
if ($userUid !== null) {
    $conditions[] = 'r.user_uid = ?';
    $types .= 's';
    $params[] = $userUid;
}

if (!empty($conditions)) {
    $sql .= ' WHERE ' . implode(' AND ', $conditions);
}

$sql .= ' ORDER BY r.created_at DESC, r.id DESC';

$stmt = mysqli_prepare($conn, $sql);
if (!$stmt) {
    respond(false, 'Gagal menyiapkan query laporan: ' . mysqli_error($conn), null, 500);
}

if ($types !== '') {
    mysqli_stmt_bind_param($stmt, $types, ...$params);
}

mysqli_stmt_execute($stmt);
$result = mysqli_stmt_get_result($stmt);

$reports = [];
while ($row = mysqli_fetch_assoc($result)) {
    $reports[] = [
        'id' => (int)$row['id'],
        'user_uid' => $row['user_uid'],
        'username' => $row['username'],
        'email' => $row['email'],
        'category' => $row['category'],
        'description' => $row['description'],
        'status' => $row['status'],
        'created_at' => $row['created_at'],
    ];
}
mysqli_stmt_close($stmt);

respond(true, 'Daftar laporan berhasil diambil.', $reports);
