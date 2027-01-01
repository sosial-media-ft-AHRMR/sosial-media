<?php
/**
 * Sinkronisasi opsional pengguna terdaftar dari Cloud Firestore (`users`) ke MySQL (`db_qcumber.users`).
 * Aktif otomatis bila environment variable Firebase dikonfigurasi di server:
 * - QCUMBER_FIREBASE_SA_PATH (Service Account JSON), atau
 * - QCUMBER_FIREBASE_EMAIL + QCUMBER_FIREBASE_PASSWORD (+ optional QCUMBER_FIREBASE_API_KEY)
 */

function qcumber_http_json(string $method, string $url, ?array $payload = null, array $headers = []): ?array
{
    $body = $payload !== null ? json_encode($payload) : null;
    if ($payload !== null) {
        $headers[] = 'Content-Type: application/json';
    }

    if (function_exists('curl_init')) {
        $ch = curl_init($url);
        curl_setopt_array($ch, [
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_CUSTOMREQUEST => $method,
            CURLOPT_TIMEOUT => 5,
            CURLOPT_CONNECTTIMEOUT => 3,
            CURLOPT_HTTPHEADER => $headers,
            CURLOPT_POSTFIELDS => $body,
        ]);
        $raw = curl_exec($ch);
        $code = (int) curl_getinfo($ch, CURLINFO_HTTP_CODE);
        curl_close($ch);
        if (!is_string($raw) || $code < 200 || $code >= 300) {
            return null;
        }
        $decoded = json_decode($raw, true);
        return is_array($decoded) ? $decoded : null;
    }

    $ctx = stream_context_create([
        'http' => [
            'method' => $method,
            'header' => implode("\r\n", $headers),
            'content' => $body ?? '',
            'timeout' => 5,
            'ignore_errors' => true,
        ],
    ]);
    $raw = @file_get_contents($url, false, $ctx);
    if (!is_string($raw)) {
        return null;
    }
    $decoded = json_decode($raw, true);
    return is_array($decoded) && !isset($decoded['error']) ? $decoded : null;
}

function qcumber_get_firebase_bearer_token(): ?string
{
    $saPath = trim((string) (getenv('QCUMBER_FIREBASE_SA_PATH') ?: ''));
    if ($saPath !== '' && is_file($saPath) && function_exists('openssl_sign')) {
        $sa = json_decode((string) file_get_contents($saPath), true);
        if (is_array($sa) && !empty($sa['client_email']) && !empty($sa['private_key'])) {
            $now = time();
            $header = rtrim(strtr(base64_encode(json_encode(['alg' => 'RS256', 'typ' => 'JWT'])), '+/', '-_'), '=');
            $claims = rtrim(strtr(base64_encode(json_encode([
                'iss' => $sa['client_email'],
                'scope' => 'https://www.googleapis.com/auth/datastore',
                'aud' => 'https://oauth2.googleapis.com/token',
                'iat' => $now,
                'exp' => $now + 3600,
            ])), '+/', '-_'), '=');
            $signingInput = $header . '.' . $claims;
            $signature = '';
            if (openssl_sign($signingInput, $signature, $sa['private_key'], OPENSSL_ALGO_SHA256)) {
                $jwt = $signingInput . '.' . rtrim(strtr(base64_encode($signature), '+/', '-_'), '=');
                $tokenResp = qcumber_http_json('POST', 'https://oauth2.googleapis.com/token', [
                    'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                    'assertion' => $jwt,
                ]);
                if (!empty($tokenResp['access_token'])) {
                    return (string) $tokenResp['access_token'];
                }
            }
        }
    }

    $fbEmail = trim((string) (getenv('QCUMBER_FIREBASE_EMAIL') ?: ''));
    $fbPass = (string) (getenv('QCUMBER_FIREBASE_PASSWORD') ?: '');
    $apiKey = trim((string) (getenv('QCUMBER_FIREBASE_API_KEY') ?: ''));
    if ($fbEmail !== '' && $fbPass !== '' && $apiKey !== '') {
        $authResp = qcumber_http_json(
            'POST',
            'https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=' . urlencode($apiKey),
            [
                'email' => $fbEmail,
                'password' => $fbPass,
                'returnSecureToken' => true,
            ]
        );
        if (!empty($authResp['idToken'])) {
            return (string) $authResp['idToken'];
        }
    }

    return null;
}

function qcumber_firestore_field_string(array $fields, string $key): ?string
{
    if (!isset($fields[$key]) || !is_array($fields[$key])) {
        return null;
    }
    $val = $fields[$key];
    if (isset($val['stringValue'])) {
        $trimmed = trim((string) $val['stringValue']);
        return $trimmed === '' ? null : $trimmed;
    }
    if (isset($val['timestampValue'])) {
        return trim((string) $val['timestampValue']);
    }
    return null;
}

/**
 * Menarik daftar user dari Cloud Firestore (`users`) jika konfigurasi auth server tersedia,
 * lalu menyimpannya ke tabel MySQL `users` dengan cooldown 30 detik.
 */
function sync_firebase_users_to_mysql(?mysqli $conn, bool $force = false): void
{
    if (!$conn) {
        return;
    }

    $lastSync = (int) ($_SESSION['qcumber_fb_sync_at'] ?? 0);
    if (!$force && (time() - $lastSync) < 30) {
        return;
    }

    $token = qcumber_get_firebase_bearer_token();
    if ($token === null) {
        return;
    }
    $_SESSION['qcumber_fb_sync_at'] = time();

    $projectId = trim((string) (getenv('QCUMBER_FIREBASE_PROJECT_ID') ?: 'qcumber-508fa'));
    $baseUrl = 'https://firestore.googleapis.com/v1/projects/' . rawurlencode($projectId) . '/databases/(default)/documents/users';

    $colRes = @mysqli_query($conn, "SHOW COLUMNS FROM `users` LIKE 'fcm_token'");
    $hasFcmColumn = $colRes instanceof mysqli_result && mysqli_num_rows($colRes) > 0;
    if ($colRes instanceof mysqli_result) {
        mysqli_free_result($colRes);
    }

    $existsStmt = @mysqli_prepare($conn, 'SELECT uid FROM users WHERE uid = ? LIMIT 1');
    $insertStmt = @mysqli_prepare(
        $conn,
        $hasFcmColumn
            ? 'INSERT INTO users (uid, name, username, email, photo_url, bio, fcm_token, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)'
            : 'INSERT INTO users (uid, name, username, email, photo_url, bio, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)'
    );
    $updateStmt = @mysqli_prepare(
        $conn,
        $hasFcmColumn
            ? 'UPDATE users SET email = ?, name = COALESCE(?, name), username = COALESCE(?, username), photo_url = COALESCE(?, photo_url), bio = COALESCE(?, bio), fcm_token = COALESCE(?, fcm_token) WHERE uid = ?'
            : 'UPDATE users SET email = ?, name = COALESCE(?, name), username = COALESCE(?, username), photo_url = COALESCE(?, photo_url), bio = COALESCE(?, bio) WHERE uid = ?'
    );
    if (!$existsStmt || !$insertStmt || !$updateStmt) {
        return;
    }

    $pageToken = null;
    for ($page = 0; $page < 5; $page++) {
        $url = $baseUrl . '?pageSize=100' . ($pageToken !== null ? '&pageToken=' . urlencode($pageToken) : '');
        $resp = qcumber_http_json('GET', $url, null, ['Authorization: Bearer ' . $token]);
        if (!is_array($resp) || empty($resp['documents']) || !is_array($resp['documents'])) {
            break;
        }

        foreach ($resp['documents'] as $doc) {
            if (!is_array($doc) || empty($doc['fields']) || !is_array($doc['fields'])) {
                continue;
            }
            $fields = $doc['fields'];
            $docNameParts = explode('/', (string) ($doc['name'] ?? ''));
            $docId = end($docNameParts);
            $uid = qcumber_firestore_field_string($fields, 'uid') ?? ($docId !== false ? trim((string) $docId) : null);
            if ($uid === null || $uid === '') {
                continue;
            }

            $email = qcumber_firestore_field_string($fields, 'email');
            if ($email === null || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
                $email = substr(preg_replace('/[^a-zA-Z0-9._-]/', '_', $uid), 0, 100) . '@qcumber.app';
            }
            $name = qcumber_firestore_field_string($fields, 'name') ?? explode('@', $email)[0];
            $username = qcumber_firestore_field_string($fields, 'username') ?? '@' . preg_replace('/\s+/', '', strtolower($name));
            $photoUrl = qcumber_firestore_field_string($fields, 'photoUrl') ?? qcumber_firestore_field_string($fields, 'photo_url');
            $bio = qcumber_firestore_field_string($fields, 'bio');
            $fcmToken = qcumber_firestore_field_string($fields, 'fcmToken') ?? qcumber_firestore_field_string($fields, 'fcm_token');
            $createdRaw = qcumber_firestore_field_string($fields, 'createdAt') ?? ($doc['createTime'] ?? null);
            $createdAt = ($createdRaw && strtotime((string) $createdRaw) !== false)
                ? date('Y-m-d H:i:s', strtotime((string) $createdRaw))
                : date('Y-m-d H:i:s');

            mysqli_stmt_bind_param($existsStmt, 's', $uid);
            mysqli_stmt_execute($existsStmt);
            mysqli_stmt_store_result($existsStmt);
            $exists = mysqli_stmt_num_rows($existsStmt) > 0;

            if ($exists) {
                if ($hasFcmColumn) {
                    mysqli_stmt_bind_param($updateStmt, 'sssssss', $email, $name, $username, $photoUrl, $bio, $fcmToken, $uid);
                } else {
                    mysqli_stmt_bind_param($updateStmt, 'ssssss', $email, $name, $username, $photoUrl, $bio, $uid);
                }
                @mysqli_stmt_execute($updateStmt);
            } else {
                if ($hasFcmColumn) {
                    mysqli_stmt_bind_param($insertStmt, 'ssssssss', $uid, $name, $username, $email, $photoUrl, $bio, $fcmToken, $createdAt);
                } else {
                    mysqli_stmt_bind_param($insertStmt, 'sssssss', $uid, $name, $username, $email, $photoUrl, $bio, $createdAt);
                }
                @mysqli_stmt_execute($insertStmt);
            }
        }

        $pageToken = !empty($resp['nextPageToken']) ? (string) $resp['nextPageToken'] : null;
        if ($pageToken === null) {
            break;
        }
    }

    mysqli_stmt_close($existsStmt);
    mysqli_stmt_close($insertStmt);
    mysqli_stmt_close($updateStmt);
}
