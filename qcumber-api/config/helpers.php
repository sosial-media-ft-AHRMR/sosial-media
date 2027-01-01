<?php
/**
 * Fungsi bantu (helpers) untuk REST API Qcumber
 */

function respond(bool $status, string $message, $data = null, int $httpCode = 200): void
{
    http_response_code($httpCode);
    echo json_encode([
        'status' => $status,
        'message' => $message,
        'data' => $data,
    ], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function require_method(array $allowed): void
{
    $method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
    if (!in_array(strtoupper($method), array_map('strtoupper', $allowed), true)) {
        respond(
            false,
            'Metode HTTP tidak diizinkan. Gunakan: ' . implode(', ', $allowed),
            null,
            405
        );
    }
}

/**
 * Membaca payload request baik dari JSON body maupun form-data / x-www-form-urlencoded
 */
function get_request_data(): array
{
    $data = $_POST;
    $raw = file_get_contents('php://input');
    if (is_string($raw) && trim($raw) !== '') {
        $decoded = json_decode($raw, true);
        if (is_array($decoded)) {
            $data = array_merge($decoded, $data);
        }
    }
    return $data;
}

function nullable_string($value): ?string
{
    if ($value === null) {
        return null;
    }
    $trimmed = trim((string)$value);
    return $trimmed === '' ? null : $trimmed;
}

function nullable_double($value): ?float
{
    if ($value === null || $value === '') {
        return null;
    }
    if (!is_numeric($value)) {
        return null;
    }
    return (float)$value;
}

function server_error(string $context, string $detail, string $clientMessage = 'Terjadi kesalahan internal server.'): void
{
    error_log('[qcumber-api] ' . $context . ': ' . $detail);
    respond(false, $clientMessage, null, 500);
}

function get_provided_token(): string
{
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
    return trim((string)$providedToken);
}

/**
 * Validasi URL/path media: hanya mengizinkan http(s):// atau path relatif uploads/ & assets/ tanpa '..'
 */
function is_safe_media_url(?string $url): bool
{
    if ($url === null || trim($url) === '') {
        return true;
    }
    $url = trim($url);
    if (strlen($url) > 500 || str_contains($url, "\0") || str_contains($url, '\\')) {
        return false;
    }
    if (str_starts_with($url, 'http://') || str_starts_with($url, 'https://')) {
        return filter_var($url, FILTER_VALIDATE_URL) !== false;
    }
    if (str_starts_with($url, 'uploads/') || str_starts_with($url, 'assets/')) {
        return !str_contains($url, '..');
    }
    return false;
}

/**
 * Menghapus file upload lokal secara aman dengan verifikasi realpath berada di dalam folder uploads/
 */
function delete_local_upload(?string $relativePath): void
{
    if (!is_string($relativePath) || !str_starts_with($relativePath, 'uploads/')) {
        return;
    }
    if (str_contains($relativePath, '..') || str_contains($relativePath, "\0")) {
        return;
    }
    $uploadsRoot = realpath(dirname(__DIR__) . DIRECTORY_SEPARATOR . 'uploads');
    if ($uploadsRoot === false) {
        return;
    }
    $candidate = realpath(dirname(__DIR__) . DIRECTORY_SEPARATOR . str_replace('/', DIRECTORY_SEPARATOR, $relativePath));
    if ($candidate === false) {
        return;
    }
    $prefix = rtrim($uploadsRoot, DIRECTORY_SEPARATOR) . DIRECTORY_SEPARATOR;
    if (str_starts_with($candidate, $prefix) && is_file($candidate)) {
        @unlink($candidate);
    }
}

/**
 * Menghapus otomatis story yang sudah melewati masa aktif 24 jam beserta file lokalnya.
 */
function purge_expired_stories(mysqli $conn): void
{
    $expiredCondition = '(expires_at IS NOT NULL AND expires_at <= NOW()) '
        . 'OR (expires_at IS NULL AND created_at <= DATE_SUB(NOW(), INTERVAL 24 HOUR))';

    $selectRes = @mysqli_query(
        $conn,
        "SELECT id, image_url FROM stories WHERE $expiredCondition"
    );
    if (!$selectRes) {
        return;
    }

    $expiredPaths = [];
    while ($row = mysqli_fetch_assoc($selectRes)) {
        if (!empty($row['image_url'])) {
            $expiredPaths[] = (string)$row['image_url'];
        }
    }
    mysqli_free_result($selectRes);

    if (empty($expiredPaths)) {
        return;
    }

    if (@mysqli_query($conn, "DELETE FROM stories WHERE $expiredCondition")) {
        foreach ($expiredPaths as $path) {
            delete_local_upload($path);
        }
    }
}

function get_base_url(): string
{
    $envBase = getenv('APP_BASE_URL');
    if ($envBase !== false && trim($envBase) !== '') {
        return rtrim(trim($envBase), '/');
    }
    $forwardedProto = strtolower(trim((string)($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '')));
    $https = ($forwardedProto === 'https')
        || (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off')
        || (($_SERVER['SERVER_PORT'] ?? null) == 443);
    $scheme = $https ? 'https' : 'http';
    $host = $_SERVER['HTTP_HOST'] ?? 'localhost';
    $scriptDir = str_replace('\\', '/', dirname($_SERVER['SCRIPT_NAME'] ?? '/qcumber-api/index.php'));
    $scriptDir = rtrim($scriptDir, '/');
    return $scheme . '://' . $host . $scriptDir;
}

/**
 * Mengubah path relatif uploads/xxx.jpg menjadi URL penuh jika bukan URL/asset Flutter
 */
function resolve_media_url(?string $path): ?string
{
    if ($path === null || trim($path) === '') {
        return null;
    }
    $path = trim($path);
    if (
        str_starts_with($path, 'http://') ||
        str_starts_with($path, 'https://') ||
        str_starts_with($path, 'assets/')
    ) {
        return $path;
    }
    return get_base_url() . '/' . ltrim($path, '/');
}

/**
 * Upload gambar dari $_FILES dengan validasi MIME dan ukuran file (maks 10 MB)
 */
function handle_image_upload(string $fieldName, string $prefix = 'img'): ?array
{
    if (!isset($_FILES[$fieldName]) || $_FILES[$fieldName]['error'] === UPLOAD_ERR_NO_FILE) {
        return null;
    }

    $file = $_FILES[$fieldName];
    if ($file['error'] !== UPLOAD_ERR_OK) {
        return ['ok' => false, 'message' => 'Upload file gagal (kode error: ' . $file['error'] . ').'];
    }

    $maxBytes = 10 * 1024 * 1024; // 10 MB
    if ($file['size'] > $maxBytes) {
        return ['ok' => false, 'message' => 'Ukuran file melebihi batas maksimal 10 MB.'];
    }

    $allowedMimeToExt = [
        'image/jpeg' => 'jpg',
        'image/png' => 'png',
        'image/webp' => 'webp',
        'image/gif' => 'gif',
    ];

    if (!function_exists('finfo_open')) {
        return ['ok' => false, 'message' => 'Ekstensi PHP fileinfo belum aktif untuk validasi upload.'];
    }
    $finfo = finfo_open(FILEINFO_MIME_TYPE);
    $mime = $finfo ? finfo_file($finfo, $file['tmp_name']) : '';
    if ($finfo) {
        finfo_close($finfo);
    }

    if (!isset($allowedMimeToExt[$mime])) {
        return ['ok' => false, 'message' => 'Format gambar harus JPG, PNG, WEBP, atau GIF.'];
    }

    if (@getimagesize($file['tmp_name']) === false) {
        return ['ok' => false, 'message' => 'File yang diunggah bukan gambar yang valid.'];
    }

    $uploadDir = dirname(__DIR__) . DIRECTORY_SEPARATOR . 'uploads';
    if (!is_dir($uploadDir) && !mkdir($uploadDir, 0755, true)) {
        return ['ok' => false, 'message' => 'Gagal membuat folder uploads/.'];
    }

    $ext = $allowedMimeToExt[$mime];
    $safeName = sprintf('%s_%s_%s.%s', $prefix, date('YmdHis'), bin2hex(random_bytes(4)), $ext);
    $targetPath = $uploadDir . DIRECTORY_SEPARATOR . $safeName;

    if (!move_uploaded_file($file['tmp_name'], $targetPath)) {
        return ['ok' => false, 'message' => 'Gagal memindahkan file yang diunggah.'];
    }

    return [
        'ok' => true,
        'path' => 'uploads/' . $safeName,
    ];
}

/**
 * Mengecek apakah suatu kolom ada di tabel MySQL (dengan cache per request).
 * Berguna agar fcm_token bersifat opsional aman bila skema DB belum dimigrasi.
 */
function has_table_column(?mysqli $conn, string $table, string $column): bool
{
    static $cache = [];
    if (!$conn) {
        return false;
    }
    $key = $table . '.' . $column;
    if (array_key_exists($key, $cache)) {
        return $cache[$key];
    }

    $safeTable = preg_replace('/[^a-zA-Z0-9_]/', '', $table);
    $safeCol = preg_replace('/[^a-zA-Z0-9_]/', '', $column);
    if ($safeTable === '' || $safeCol === '') {
        $cache[$key] = false;
        return false;
    }

    $escapedCol = mysqli_real_escape_string($conn, $safeCol);
    $res = @mysqli_query($conn, "SHOW COLUMNS FROM `$safeTable` LIKE '$escapedCol'");
    $exists = $res instanceof mysqli_result && mysqli_num_rows($res) > 0;
    if ($res instanceof mysqli_result) {
        mysqli_free_result($res);
    }
    $cache[$key] = $exists;
    return $exists;
}

/**
 * Menyiapkan mysqli_stmt atau menghentikan request dengan JSON 500 yang aman (tanpa bocor detail SQL).
 */
function prepare_or_fail(mysqli $conn, string $sql, string $context): mysqli_stmt
{
    $stmt = @mysqli_prepare($conn, $sql);
    if (!$stmt) {
        server_error($context, mysqli_error($conn));
    }
    return $stmt;
}

function get_firebase_auth_token_header(): string
{
    $fbHeader = trim((string)($_SERVER['HTTP_X_FIREBASE_AUTH'] ?? ''));
    if ($fbHeader !== '') {
        return preg_replace('/^Bearer\s+/i', '', $fbHeader) ?? '';
    }

    // Jika API_TOKEN tidak dipakai, izinkan juga Bearer JWT standar pada Authorization header
    $apiToken = getenv('API_TOKEN');
    if ($apiToken === false || trim($apiToken) === '') {
        $authHeader = $_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '';
        if ($authHeader === '' && function_exists('getallheaders')) {
            foreach (getallheaders() as $name => $val) {
                if (strcasecmp($name, 'Authorization') === 0) {
                    $authHeader = $val;
                    break;
                }
            }
        }
        if (preg_match('/^Bearer\s+([A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+)$/', trim($authHeader), $m)) {
            return $m[1];
        }
    }

    return '';
}

function decode_base64url_json(string $part): ?array
{
    $remainder = strlen($part) % 4;
    if ($remainder > 0) {
        $part .= str_repeat('=', 4 - $remainder);
    }
    $decoded = base64_decode(strtr($part, '-_', '+/'), true);
    if (!is_string($decoded)) {
        return null;
    }
    $json = json_decode($decoded, true);
    return is_array($json) ? $json : null;
}

function fetch_firebase_securetoken_certs(): array
{
    $cacheFile = rtrim(sys_get_temp_dir(), DIRECTORY_SEPARATOR) . DIRECTORY_SEPARATOR . 'qcumber_firebase_certs.json';
    if (is_file($cacheFile)) {
        $cached = json_decode((string)@file_get_contents($cacheFile), true);
        if (is_array($cached) && !empty($cached['certs']) && ((int)($cached['expires_at'] ?? 0) > time())) {
            return $cached['certs'];
        }
    }

    $url = 'https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com';
    $raw = null;
    $maxAge = 3600;

    if (function_exists('curl_init')) {
        $ch = curl_init($url);
        curl_setopt_array($ch, [
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_TIMEOUT => 5,
            CURLOPT_CONNECTTIMEOUT => 3,
            CURLOPT_HEADER => true,
        ]);
        $resp = curl_exec($ch);
        $code = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
        $headerSize = (int)curl_getinfo($ch, CURLINFO_HEADER_SIZE);
        curl_close($ch);
        if (is_string($resp) && $code >= 200 && $code < 300) {
            $headersStr = substr($resp, 0, $headerSize);
            $raw = substr($resp, $headerSize);
            if (preg_match('/cache-control:[^\r\n]*max-age=(\d+)/i', $headersStr, $m)) {
                $maxAge = max(300, (int)$m[1]);
            }
        }
    } else {
        $ctx = stream_context_create(['http' => ['timeout' => 5]]);
        $resp = @file_get_contents($url, false, $ctx);
        if (is_string($resp)) {
            $raw = $resp;
        }
    }

    $certs = is_string($raw) ? json_decode($raw, true) : null;
    if (!is_array($certs) || empty($certs)) {
        return [];
    }

    @file_put_contents($cacheFile, json_encode([
        'certs' => $certs,
        'expires_at' => time() + $maxAge,
    ]));

    return $certs;
}

/**
 * Memverifikasi Firebase ID Token (RS256 JWT) tanpa dependensi eksternal.
 * Mengembalikan UID (`sub`) jika valid, atau null jika tidak valid.
 */
function verify_firebase_id_token(string $idToken, string $projectId = 'qcumber-508fa'): ?string
{
    $segments = explode('.', trim($idToken));
    if (count($segments) !== 3) {
        return null;
    }

    [$headerB64, $payloadB64, $sigB64] = $segments;
    $header = decode_base64url_json($headerB64);
    $payload = decode_base64url_json($payloadB64);
    if (!$header || !$payload) {
        return null;
    }

    if (($header['alg'] ?? '') !== 'RS256' || empty($header['kid'])) {
        return null;
    }

    $now = time();
    $issExpected = 'https://securetoken.google.com/' . $projectId;
    if (
        ($payload['aud'] ?? '') !== $projectId ||
        ($payload['iss'] ?? '') !== $issExpected ||
        ((int)($payload['exp'] ?? 0) <= $now) ||
        ((int)($payload['iat'] ?? 0) > $now + 300) ||
        empty($payload['sub']) ||
        !is_string($payload['sub'])
    ) {
        return null;
    }

    if (!function_exists('openssl_verify') || !function_exists('openssl_pkey_get_public')) {
        return null;
    }

    $certs = fetch_firebase_securetoken_certs();
    $kid = (string)$header['kid'];
    if (empty($certs[$kid])) {
        return null;
    }

    $remainder = strlen($sigB64) % 4;
    if ($remainder > 0) {
        $sigB64 .= str_repeat('=', 4 - $remainder);
    }
    $signature = base64_decode(strtr($sigB64, '-_', '+/'), true);
    if (!is_string($signature)) {
        return null;
    }

    $pubKey = @openssl_pkey_get_public($certs[$kid]);
    if ($pubKey === false) {
        return null;
    }

    $verified = openssl_verify($headerB64 . '.' . $payloadB64, $signature, $pubKey, OPENSSL_ALGO_SHA256);
    if ($verified !== 1) {
        return null;
    }

    return (string)$payload['sub'];
}

/**
 * Validasi kepemilikan UID menggunakan Firebase ID Token bila header dikirim
 * atau bila env REQUIRE_FIREBASE_AUTH=1 aktif.
 */
function require_uid_authorization(?string $claimedUid, bool $allowApiTokenBypass = false): ?string
{
    $projectId = trim((string)(getenv('QCUMBER_FIREBASE_PROJECT_ID') ?: 'qcumber-508fa'));
    $rawToken = get_firebase_auth_token_header();

    if ($rawToken !== '') {
        $verifiedUid = verify_firebase_id_token($rawToken, $projectId);
        if ($verifiedUid === null) {
            respond(false, 'Firebase ID Token tidak valid atau telah kedaluwarsa.', null, 401);
        }
        if ($claimedUid !== null && $claimedUid !== '' && !hash_equals($verifiedUid, $claimedUid)) {
            respond(false, 'Anda tidak berhak melakukan aksi atas nama UID pengguna lain.', null, 403);
        }
        return $verifiedUid;
    }

    $requireAuth = trim((string)(getenv('REQUIRE_FIREBASE_AUTH') ?: '0')) === '1';
    if ($requireAuth) {
        if ($allowApiTokenBypass) {
            $apiToken = trim((string)(getenv('API_TOKEN') ?: ''));
            $provided = get_provided_token();
            if ($apiToken !== '' && $provided !== '' && hash_equals($apiToken, $provided)) {
                return null;
            }
        }
        respond(false, 'Autentikasi Firebase ID Token (X-Firebase-Auth) wajib disertakan.', null, 401);
    }

    return null;
}

/**
 * Mengecek apakah request menyertakan ADMIN_TOKEN atau API_TOKEN yang valid.
 */
function has_valid_admin_or_api_token(): bool
{
    $adminTokenEnv = trim((string)(getenv('ADMIN_TOKEN') ?: ''));
    $sharedTokenEnv = trim((string)(getenv('API_TOKEN') ?: ''));
    $requiredToken = $adminTokenEnv !== '' ? $adminTokenEnv : $sharedTokenEnv;
    if ($requiredToken === '') {
        return false;
    }
    $provided = get_provided_token();
    return $provided !== '' && hash_equals($requiredToken, $provided);
}
