<?php
/**
 * Konfigurasi koneksi database MySQL & helper autentikasi admin Qcumber.
 * Digunakan oleh seluruh halaman di qcumber-admin/.
 */

if (session_status() === PHP_SESSION_NONE) {
    @ini_set('session.use_strict_mode', '1');
    $isHttps = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off')
        || (($_SERVER['SERVER_PORT'] ?? null) == 443);
    session_set_cookie_params([
        'lifetime' => 0,
        'path' => '/',
        'secure' => $isHttps,
        'httponly' => true,
        'samesite' => 'Lax',
    ]);
    session_start();
}

// Kredensial database (mendukung environment variable saat hosting, fallback XAMPP lokal)
define('DB_HOST', getenv('QCUMBER_DB_HOST') ?: 'localhost');
define('DB_USER', getenv('QCUMBER_DB_USER') ?: 'root');
define('DB_PASS', getenv('QCUMBER_DB_PASS') !== false ? getenv('QCUMBER_DB_PASS') : '');
define('DB_NAME', getenv('QCUMBER_DB_NAME') ?: 'db_qcumber');

// Kredensial akun Admin Web
// CATATAN KEAMANAN: Fallback 'admin' / 'admin123' hanya untuk demo lokal XAMPP.
// Saat di-hosting, wajib set environment variable QCUMBER_ADMIN_USER & QCUMBER_ADMIN_PASS.
define('ADMIN_USERNAME', getenv('QCUMBER_ADMIN_USER') ?: 'admin');
define('ADMIN_PASSWORD', getenv('QCUMBER_ADMIN_PASS') ?: 'admin123');

// Gunakan error mode terkontrol agar halaman admin tetap menampilkan pesan yang jelas
// jika service MySQL belum dijalankan atau database db_qcumber belum dibuat.
mysqli_report(MYSQLI_REPORT_OFF);

$conn = @mysqli_connect(DB_HOST, DB_USER, DB_PASS, DB_NAME);
$db_error = null;

if (!$conn) {
    $db_error = 'Koneksi ke database "' . DB_NAME . '" gagal: ' . mysqli_connect_error()
        . '. Pastikan service Apache dan MySQL di XAMPP Control Panel sudah aktif dan database db_qcumber sudah tersedia.';
} else {
    mysqli_set_charset($conn, 'utf8mb4');
}

/**
 * Memverifikasi kredensial admin.
 */
function verify_admin_credentials(string $username, string $password): bool
{
    return hash_equals(ADMIN_USERNAME, $username)
        && hash_equals(ADMIN_PASSWORD, $password);
}

/**
 * Memeriksa apakah admin sudah login ke $_SESSION.
 */
function is_admin_logged_in(): bool
{
    return isset($_SESSION['admin_logged_in'])
        && $_SESSION['admin_logged_in'] === true
        && !empty($_SESSION['admin_username']);
}

/**
 * Melindungi halaman agar hanya bisa diakses oleh admin yang sudah login.
 */
function require_admin_login(): void
{
    if (!is_admin_logged_in()) {
        header('Location: login.php');
        exit;
    }
}

/**
 * Membuat / mengambil token CSRF di session.
 */
function get_csrf_token(): string
{
    if (empty($_SESSION['csrf_token'])) {
        $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
    }
    return $_SESSION['csrf_token'];
}

/**
 * Memvalidasi token CSRF dari permintaan POST.
 */
function verify_csrf_token(?string $token): bool
{
    if (empty($_SESSION['csrf_token']) || empty($token)) {
        return false;
    }
    return hash_equals($_SESSION['csrf_token'], $token);
}

/**
 * Escape HTML untuk mencegah XSS saat menampilkan data ke browser.
 */
function e(?string $value): string
{
    return htmlspecialchars((string) ($value ?? ''), ENT_QUOTES, 'UTF-8');
}

/**
 * Memformat timestamp MySQL menjadi tampilan yang rapi.
 */
function format_datetime(?string $datetime): string
{
    if (empty($datetime)) {
        return '-';
    }
    $ts = strtotime($datetime);
    if ($ts === false) {
        return e($datetime);
    }
    return date('d M Y, H:i', $ts);
}

/**
 * Memformat timestamp menjadi waktu relatif singkat (misal 2m, 1j, Kemarin).
 */
function format_relative_time(?string $datetime): string
{
    if (empty($datetime)) {
        return 'Baru-baru ini';
    }
    $ts = strtotime($datetime);
    if ($ts === false) {
        return '-';
    }
    $diff = time() - $ts;
    if ($diff < 60) {
        return 'Baru saja';
    }
    if ($diff < 3600) {
        return floor($diff / 60) . 'm';
    }
    if ($diff < 86400) {
        return floor($diff / 3600) . 'j';
    }
    if ($diff < 172800) {
        return 'Kemarin';
    }
    $days = floor($diff / 86400);
    if ($days < 30) {
        return $days . ' hari lalu';
    }
    return date('d M Y', $ts);
}

/**
 * Mengubah nilai URL media/gambar dari database menjadi URL yang dapat dimuat browser admin.
 */
function resolve_media_url(?string $rawUrl): ?string
{
    $url = trim((string) ($rawUrl ?? ''));
    if ($url === '') {
        return null;
    }

    if (stripos($url, 'data:image/') === 0) {
        return $url;
    }

    // Ubah host Android emulator (10.0.2.2) menjadi host akses browser saat ini
    if (preg_match('#^https?://#i', $url)) {
        $host = $_SERVER['HTTP_HOST'] ?? 'localhost';
        return preg_replace('#^(https?://)10\.0\.2\.2(?=[/:]|$)#i', '$1' . $host, $url);
    }

    $normalized = ltrim(str_replace('\\', '/', $url), '/');
    if (strpos($normalized, '..') !== false) {
        return null;
    }

    $rootDir = dirname(__DIR__);
    if (is_file($rootDir . '/' . $normalized)) {
        $segments = array_map('rawurlencode', explode('/', $normalized));
        return implode('/', $segments);
    }

    $segments = array_map('rawurlencode', explode('/', $normalized));
    return '/qcumber-api/' . implode('/', $segments);
}
