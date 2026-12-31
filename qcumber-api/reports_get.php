<?php
/**
 * GET /reports_get.php
 * Mengambil daftar laporan masalah (filter opsional ?status=&user_uid=).
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';

require_method(['GET']);

// Pengamanan opsional berbasis env:
// Jika ADMIN_TOKEN atau API_TOKEN diset, wajibkan token valid untuk melihat semua laporan.
// Jika belum diset (mode dev lokal), tetap dapat diakses untuk kebutuhan pengujian.
$adminTokenEnv = getenv('ADMIN_TOKEN');
$sharedTokenEnv = getenv('API_TOKEN');
$requiredToken = ($adminTokenEnv !== false && trim($adminTokenEnv) !== '')
    ? trim($adminTokenEnv)
    : (($sharedTokenEnv !== false && trim($sharedTokenEnv) !== '') ? trim($sharedTokenEnv) : '');
$isAdminAuthorized = false;
if ($requiredToken !== '') {
    $provided = get_provided_token();
    if ($provided === '' || !hash_equals($requiredToken, $provided)) {
        respond(false, 'Akses ditolak. Token admin diperlukan.', null, 401);
    }
    $isAdminAuthorized = true;
}

$status = nullable_string($_GET['status'] ?? null);
$userUid = nullable_string($_GET['user_uid'] ?? null);
$limit = isset($_GET['limit']) ? max(1, min(100, (int)$_GET['limit'])) : 50;
$offset = isset($_GET['offset']) ? max(0, (int)$_GET['offset']) : 0;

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

$sql .= ' ORDER BY r.created_at DESC, r.id DESC LIMIT ? OFFSET ?';
$types .= 'ii';
$params[] = $limit;
$params[] = $offset;

$stmt = mysqli_prepare($conn, $sql);
if (!$stmt) {
    server_error('reports_get prepare', mysqli_error($conn));
}

mysqli_stmt_bind_param($stmt, $types, ...$params);

mysqli_stmt_execute($stmt);
$result = mysqli_stmt_get_result($stmt);

$reports = [];
while ($row = mysqli_fetch_assoc($result)) {
    $item = [
        'id' => (int)$row['id'],
        'user_uid' => $row['user_uid'],
        'username' => $row['username'],
        'category' => $row['category'],
        'description' => $row['description'],
        'status' => $row['status'],
        'created_at' => $row['created_at'],
    ];
    if ($isAdminAuthorized) {
        $item['email'] = $row['email'];
    }
    $reports[] = $item;
}
mysqli_stmt_close($stmt);

respond(true, 'Daftar laporan berhasil diambil.', $reports);
