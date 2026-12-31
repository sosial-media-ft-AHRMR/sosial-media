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
