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

function get_base_url(): string
{
    $https = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off')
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

    $finfo = finfo_open(FILEINFO_MIME_TYPE);
    $mime = $finfo ? finfo_file($finfo, $file['tmp_name']) : ($file['type'] ?? '');
    if ($finfo) {
        finfo_close($finfo);
    }

    if (!isset($allowedMimeToExt[$mime])) {
        return ['ok' => false, 'message' => 'Format gambar harus JPG, PNG, WEBP, atau GIF.'];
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
