<?php
/**
 * Helper pengiriman Push Notification gratis via Firebase Cloud Messaging (FCM) HTTP v1 API.
 * Tidak memerlukan Cloud Functions / Firebase Blaze Plan.
 *
 * Cara kerja:
 * 1. Membaca kredensial Service Account JSON lokal (tidak di-commit ke Git):
 *    - env QCUMBER_FIREBASE_SA_PATH / FIREBASE_SERVICE_ACCOUNT_PATH, atau
 *    - qcumber-api/config/firebase-service-account.json, atau
 *    - qcumber-api/config/*firebase-adminsdk*.json
 * 2. Jika file Service Account belum ada, helper melakukan fallback aman (tidak memblokir endpoint).
 * 3. Mengambil OAuth2 Access Token Google via RS256 JWT (di-cache sementara di folder temp OS).
 * 4. Mengambil fcmToken penerima dari Firestore (`users/{uid}`) dan fallback ke MySQL (`users.fcm_token`).
 * 5. Mengirim payload ke FCM HTTP v1 API (`projects/{projectId}/messages:send`).
 */

function qcumber_fcm_find_service_account(): ?array
{
    $candidates = [];
    $envPath = trim((string)(getenv('QCUMBER_FIREBASE_SA_PATH') ?: getenv('FIREBASE_SERVICE_ACCOUNT_PATH') ?: ''));
    if ($envPath !== '') {
        $candidates[] = $envPath;
    }

    $configDir = __DIR__;
    $candidates[] = $configDir . DIRECTORY_SEPARATOR . 'firebase-service-account.json';

    $globMatches = glob($configDir . DIRECTORY_SEPARATOR . '*firebase-adminsdk*.json');
    if (is_array($globMatches)) {
        foreach ($globMatches as $match) {
            $candidates[] = $match;
        }
    }

    foreach ($candidates as $path) {
        if (!is_string($path) || $path === '' || !is_file($path)) {
            continue;
        }
        $raw = @file_get_contents($path);
        if (!is_string($raw) || $raw === '') {
            continue;
        }
        $decoded = json_decode($raw, true);
        if (
            is_array($decoded) &&
            !empty($decoded['client_email']) &&
            !empty($decoded['private_key']) &&
            !empty($decoded['project_id'])
        ) {
            return $decoded;
        }
    }

    return null;
}

function qcumber_fcm_http_json(string $method, string $url, ?array $payload = null, array $headers = [], int $timeoutSeconds = 6): array
{
    $body = $payload !== null ? json_encode($payload, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES) : null;
    if ($payload !== null) {
        $headers[] = 'Content-Type: application/json';
    }

    if (function_exists('curl_init')) {
        $ch = curl_init($url);
        curl_setopt_array($ch, [
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_CUSTOMREQUEST => $method,
            CURLOPT_TIMEOUT => $timeoutSeconds,
            CURLOPT_CONNECTTIMEOUT => 3,
            CURLOPT_HTTPHEADER => $headers,
            CURLOPT_POSTFIELDS => $body,
        ]);
        $raw = curl_exec($ch);
        $code = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
        $curlErr = curl_error($ch);
        curl_close($ch);

        $decoded = is_string($raw) ? json_decode($raw, true) : null;
        return [
            'ok' => $code >= 200 && $code < 300,
            'http_code' => $code,
            'body' => is_array($decoded) ? $decoded : null,
            'raw' => is_string($raw) ? $raw : '',
            'error' => $curlErr,
        ];
    }

    $ctx = stream_context_create([
        'http' => [
            'method' => $method,
            'header' => implode("\r\n", $headers),
            'content' => $body ?? '',
            'timeout' => $timeoutSeconds,
            'ignore_errors' => true,
        ],
    ]);
    $raw = @file_get_contents($url, false, $ctx);
    $code = 0;
    if (isset($http_response_header) && is_array($http_response_header)) {
        foreach ($http_response_header as $line) {
            if (preg_match('/^HTTP\/\S+\s+(\d{3})/', $line, $m)) {
                $code = (int)$m[1];
                break;
            }
        }
    }
    $decoded = is_string($raw) ? json_decode($raw, true) : null;
    return [
        'ok' => $code >= 200 && $code < 300,
        'http_code' => $code,
        'body' => is_array($decoded) ? $decoded : null,
        'raw' => is_string($raw) ? $raw : '',
        'error' => '',
    ];
}

function qcumber_fcm_base64url(string $data): string
{
    return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
}

function qcumber_fcm_get_access_token(array $sa): ?string
{
    if (!function_exists('openssl_sign')) {
        return null;
    }

    $cacheKey = md5((string)$sa['client_email'] . '|' . (string)$sa['project_id']);
    $cacheFile = rtrim(sys_get_temp_dir(), DIRECTORY_SEPARATOR) . DIRECTORY_SEPARATOR . 'qcumber_fcm_token_' . $cacheKey . '.json';
    if (is_file($cacheFile)) {
        $cached = json_decode((string)@file_get_contents($cacheFile), true);
        if (is_array($cached) && !empty($cached['access_token']) && ((int)($cached['expires_at'] ?? 0) > time() + 60)) {
            return (string)$cached['access_token'];
        }
    }

    $now = time();
    $header = qcumber_fcm_base64url((string)json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
    $claims = qcumber_fcm_base64url((string)json_encode([
        'iss' => $sa['client_email'],
        'scope' => 'https://www.googleapis.com/auth/firebase.messaging https://www.googleapis.com/auth/datastore',
        'aud' => 'https://oauth2.googleapis.com/token',
        'iat' => $now,
        'exp' => $now + 3600,
    ]));

    $signingInput = $header . '.' . $claims;
    $signature = '';
    if (!@openssl_sign($signingInput, $signature, $sa['private_key'], OPENSSL_ALGO_SHA256)) {
        return null;
    }

    $jwt = $signingInput . '.' . qcumber_fcm_base64url($signature);
    $resp = qcumber_fcm_http_json('POST', 'https://oauth2.googleapis.com/token', [
        'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        'assertion' => $jwt,
    ]);

    if (!$resp['ok'] || empty($resp['body']['access_token'])) {
        return null;
    }

    $accessToken = (string)$resp['body']['access_token'];
    $expiresIn = (int)($resp['body']['expires_in'] ?? 3600);
    @file_put_contents($cacheFile, json_encode([
        'access_token' => $accessToken,
        'expires_at' => $now + $expiresIn,
    ]));

    return $accessToken;
}

function qcumber_fcm_fetch_token_from_firestore(string $projectId, string $accessToken, string $uid): ?string
{
    $url = sprintf(
        'https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/users/%s',
        rawurlencode($projectId),
        rawurlencode($uid)
    );
    $resp = qcumber_fcm_http_json('GET', $url, null, ['Authorization: Bearer ' . $accessToken]);
    if (!$resp['ok'] || !is_array($resp['body']['fields'] ?? null)) {
        return null;
    }

    $fields = $resp['body']['fields'];
    foreach (['fcmToken', 'fcm_token'] as $fieldName) {
        if (isset($fields[$fieldName]['stringValue'])) {
            $token = trim((string)$fields[$fieldName]['stringValue']);
            if ($token !== '') {
                return $token;
            }
        }
    }

    return null;
}

function qcumber_fcm_fetch_token_from_mysql(?mysqli $conn, string $uid): ?string
{
    if (!$conn || !function_exists('has_table_column') || !has_table_column($conn, 'users', 'fcm_token')) {
        return null;
    }

    $stmt = @mysqli_prepare($conn, 'SELECT fcm_token FROM users WHERE uid = ? LIMIT 1');
    if (!$stmt) {
        return null;
    }
    mysqli_stmt_bind_param($stmt, 's', $uid);
    mysqli_stmt_execute($stmt);
    $res = mysqli_stmt_get_result($stmt);
    $row = $res ? mysqli_fetch_assoc($res) : null;
    mysqli_stmt_close($stmt);

    $token = trim((string)($row['fcm_token'] ?? ''));
    return $token !== '' ? $token : null;
}

/**
 * Mengirim Push Notification ke perangkat penerima menggunakan FCM HTTP v1 API.
 * Selalu aman dipanggil (tidak melempar fatal error bila SA JSON tidak ada / offline).
 *
 * @return array{sent: bool, skipped: bool, http_code: int, message_id: ?string, reason: ?string}
 */
function qcumber_send_fcm_to_user(
    ?mysqli $conn,
    string $targetUid,
    string $title,
    string $body,
    array $data = []
): array {
    $targetUid = trim($targetUid);
    if ($targetUid === '') {
        return ['sent' => false, 'skipped' => true, 'http_code' => 0, 'message_id' => null, 'reason' => 'target_uid kosong.'];
    }

    $sa = qcumber_fcm_find_service_account();
    if ($sa === null) {
        return [
            'sent' => false,
            'skipped' => true,
            'http_code' => 0,
            'message_id' => null,
            'reason' => 'Service Account JSON belum tersedia di qcumber-api/config/firebase-service-account.json.',
        ];
    }

    $accessToken = qcumber_fcm_get_access_token($sa);
    if ($accessToken === null) {
        return [
            'sent' => false,
            'skipped' => false,
            'http_code' => 0,
            'message_id' => null,
            'reason' => 'Gagal mendapatkan OAuth2 access token Google (pastikan OpenSSL PHP aktif & koneksi internet tersedia).',
        ];
    }

    $projectId = (string)$sa['project_id'];
    $deviceToken = qcumber_fcm_fetch_token_from_firestore($projectId, $accessToken, $targetUid);
    if ($deviceToken === null) {
        $deviceToken = qcumber_fcm_fetch_token_from_mysql($conn, $targetUid);
    }

    if ($deviceToken === null) {
        return [
            'sent' => false,
            'skipped' => true,
            'http_code' => 0,
            'message_id' => null,
            'reason' => 'Pengguna penerima belum memiliki fcmToken aktif.',
        ];
    }

    // FCM HTTP v1 API mewajibkan seluruh nilai di object `data` bertipe string.
    $stringData = [
        'title' => $title,
        'body' => $body,
        'click_action' => 'FLUTTER_NOTIFICATION_CLICK',
    ];
    foreach ($data as $k => $v) {
        if ($v !== null && trim((string)$v) !== '') {
            $stringData[(string)$k] = (string)$v;
        }
    }

    $fcmPayload = [
        'message' => [
            'token' => $deviceToken,
            'notification' => [
                'title' => $title,
                'body' => $body,
            ],
            'data' => $stringData,
            'android' => [
                'priority' => 'high',
                'notification' => [
                    'channel_id' => 'qcumber_push_channel_v2',
                    'sound' => 'default',
                    'click_action' => 'FLUTTER_NOTIFICATION_CLICK',
                ],
            ],
        ],
    ];

    $fcmUrl = sprintf('https://fcm.googleapis.com/v1/projects/%s/messages:send', rawurlencode($projectId));
    $resp = qcumber_fcm_http_json('POST', $fcmUrl, $fcmPayload, ['Authorization: Bearer ' . $accessToken]);

    if ($resp['ok']) {
        return [
            'sent' => true,
            'skipped' => false,
            'http_code' => (int)$resp['http_code'],
            'message_id' => isset($resp['body']['name']) ? (string)$resp['body']['name'] : null,
            'reason' => null,
        ];
    }

    $errMsg = (string)($resp['body']['error']['message'] ?? $resp['error'] ?? 'Gagal mengirim ke FCM.');
    error_log('[qcumber-api][fcm] HTTP ' . $resp['http_code'] . ': ' . $errMsg);

    // Bersihkan fcm_token mati di MySQL jika FCM menyatakan UNREGISTERED / NOT_FOUND
    $isDeadToken = ((int)$resp['http_code'] === 404)
        || stripos($errMsg, 'UNREGISTERED') !== false
        || stripos($errMsg, 'Requested entity was not found') !== false;
    if ($isDeadToken && $conn && function_exists('has_table_column') && has_table_column($conn, 'users', 'fcm_token')) {
        $clearStmt = @mysqli_prepare($conn, 'UPDATE users SET fcm_token = NULL WHERE uid = ? AND fcm_token = ?');
        if ($clearStmt) {
            mysqli_stmt_bind_param($clearStmt, 'ss', $targetUid, $deviceToken);
            @mysqli_stmt_execute($clearStmt);
            mysqli_stmt_close($clearStmt);
        }
    }

    return [
        'sent' => false,
        'skipped' => false,
        'http_code' => (int)$resp['http_code'],
        'message_id' => null,
        'reason' => $errMsg,
    ];
}
