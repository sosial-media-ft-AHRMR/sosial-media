<?php
/**
 * Koneksi Database MySQL menggunakan mysqli
 * Aplikasi Sosial Media Qcumber - REST API Backend
 */

header('Content-Type: application/json; charset=utf-8');

// Catatan Keamanan CORS:
// - Default '*' hanya ditujukan untuk pengembangan lokal (XAMPP / Emulator / Postman).
// - Di produksi, batasi origin lewat environment variable ALLOWED_ORIGINS, mis.:
//   ALLOWED_ORIGINS="https://app.qcumber.id,https://admin.qcumber.id"
$allowedOriginsEnv = getenv('ALLOWED_ORIGINS');
if ($allowedOriginsEnv !== false && trim($allowedOriginsEnv) !== '') {
    $allowedOrigins = array_map('trim', explode(',', $allowedOriginsEnv));
    $requestOrigin = $_SERVER['HTTP_ORIGIN'] ?? '';
    if ($requestOrigin !== '' && in_array($requestOrigin, $allowedOrigins, true)) {
        header('Access-Control-Allow-Origin: ' . $requestOrigin);
        header('Vary: Origin');
    }
} else {
    header('Access-Control-Allow-Origin: *');
}
header('Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Authorization, X-API-Token, X-Firebase-Auth, X-Requested-With');

if (isset($_SERVER['REQUEST_METHOD']) && $_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(204);
    exit;
}

// Catatan Keamanan Validasi Token (Mutasi Data: POST / PUT / DELETE):
// - Untuk keamanan produksi penuh, verifikasi Firebase ID Token
//   (Authorization: Bearer <idToken>) di server agar user_uid tidak bisa dipalsukan klien.
// - Sebagai pengamanan awal berbasis env, set API_TOKEN lalu kirim header
//   "Authorization: Bearer <API_TOKEN>" atau "X-API-Token: <API_TOKEN>" pada request mutasi.
//   Jika API_TOKEN belum diset (mode dev lokal), pengecekan ini dilewati agar tidak memutus alur tes.
$apiToken = getenv('API_TOKEN');
$requestMethod = strtoupper($_SERVER['REQUEST_METHOD'] ?? 'GET');
if ($apiToken !== false && trim($apiToken) !== '' && in_array($requestMethod, ['POST', 'PUT', 'DELETE'], true)) {
    $authHeader = $_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '';
    if ($authHeader === '' && function_exists('getallheaders')) {
        foreach (getallheaders() as $headerName => $headerValue) {
            if (strcasecmp($headerName, 'Authorization') === 0) {
                $authHeader = $headerValue;
                break;
            }
        }
    }

    $providedToken = $_SERVER['HTTP_X_API_TOKEN'] ?? '';
    if ($providedToken === '' && preg_match('/^Bearer\s+(.+)$/i', $authHeader, $matches)) {
        $providedToken = trim($matches[1]);
    }

    if ($providedToken === '' || !hash_equals(trim($apiToken), $providedToken)) {
        http_response_code(401);
        echo json_encode([
            'status' => false,
            'message' => 'Token otorisasi tidak valid atau tidak ditemukan.',
            'data' => null,
        ], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
        exit;
    }
}

if (!extension_loaded('mysqli')) {
    http_response_code(500);
    echo json_encode([
        'status' => false,
        'message' => 'Ekstensi PHP mysqli belum aktif. Aktifkan extension=mysqli di konfigurasi php.ini lalu restart web server.',
        'data' => null,
    ], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

// Nonaktifkan exception otomatis mysqli di PHP 8+ agar error selalu kembali sebagai JSON rapi
mysqli_report(MYSQLI_REPORT_OFF);

$db_host = getenv('DB_HOST') ?: 'localhost';
$db_user = getenv('DB_USER') ?: 'root';
$db_pass = getenv('DB_PASS') !== false ? getenv('DB_PASS') : '';
$db_name = getenv('DB_NAME') ?: 'db_qcumber';
$db_port = (int)(getenv('DB_PORT') ?: 3306);

$conn = mysqli_connect($db_host, $db_user, $db_pass, $db_name, $db_port);

if (!$conn) {
    error_log('[qcumber-api] Koneksi database gagal: ' . mysqli_connect_error());
    http_response_code(500);
    echo json_encode([
        'status' => false,
        'message' => 'Koneksi database gagal. Periksa layanan MySQL dan konfigurasi koneksi.',
        'data' => null,
    ], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

mysqli_set_charset($conn, 'utf8mb4');
