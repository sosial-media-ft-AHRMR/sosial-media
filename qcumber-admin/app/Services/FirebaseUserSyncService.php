<?php

namespace App\Services;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Throwable;

class FirebaseUserSyncService
{
    public function sync(Request $request, bool $force = false): void
    {
        $lastSync = (int) $request->session()->get('qcumber_fb_sync_at', 0);
        if (!$force && (time() - $lastSync) < 30) {
            return;
        }

        $token = $this->getBearerToken();
        if ($token === null) {
            return;
        }
        $request->session()->put('qcumber_fb_sync_at', time());

        try {
            $projectId = trim((string) env('QCUMBER_FIREBASE_PROJECT_ID', 'qcumber-508fa'));
            $baseUrl = 'https://firestore.googleapis.com/v1/projects/' . rawurlencode($projectId) . '/databases/(default)/documents/users';

            $pageToken = null;
            for ($page = 0; $page < 5; $page++) {
                $params = ['pageSize' => 100];
                if ($pageToken !== null) {
                    $params['pageToken'] = $pageToken;
                }
                $resp = Http::timeout(5)->withToken($token)->get($baseUrl, $params);
                if (!$resp->successful()) {
                    break;
                }
                $data = $resp->json();
                if (!is_array($data) || empty($data['documents'])) {
                    break;
                }

                foreach ($data['documents'] as $doc) {
                    if (!is_array($doc) || empty($doc['fields'])) {
                        continue;
                    }
                    $fields = $doc['fields'];
                    $parts = explode('/', (string) ($doc['name'] ?? ''));
                    $docId = end($parts);
                    $uid = $this->fieldString($fields, 'uid') ?? ($docId !== false ? trim((string) $docId) : null);
                    if ($uid === null || $uid === '') {
                        continue;
                    }

                    $email = $this->fieldString($fields, 'email');
                    if ($email === null || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
                        $email = substr(preg_replace('/[^a-zA-Z0-9._-]/', '_', $uid), 0, 100) . '@qcumber.app';
                    }
                    $name = $this->fieldString($fields, 'name') ?? explode('@', $email)[0];
                    $username = $this->fieldString($fields, 'username') ?? '@' . preg_replace('/\s+/', '', strtolower($name));
                    $photoUrl = $this->fieldString($fields, 'photoUrl') ?? $this->fieldString($fields, 'photo_url');
                    $bio = $this->fieldString($fields, 'bio');
                    $createdRaw = $this->fieldString($fields, 'createdAt') ?? ($doc['createTime'] ?? null);
                    $createdAt = ($createdRaw && strtotime((string) $createdRaw) !== false)
                        ? date('Y-m-d H:i:s', strtotime((string) $createdRaw))
                        : date('Y-m-d H:i:s');

                    $exists = DB::table('users')->where('uid', $uid)->exists();
                    if ($exists) {
                        DB::table('users')->where('uid', $uid)->update([
                            'email' => $email,
                            'name' => $name,
                            'username' => $username,
                            'photo_url' => $photoUrl,
                            'bio' => $bio,
                        ]);
                    } else {
                        DB::table('users')->insertOrIgnore([
                            'uid' => $uid,
                            'name' => $name,
                            'username' => $username,
                            'email' => $email,
                            'photo_url' => $photoUrl,
                            'bio' => $bio,
                            'created_at' => $createdAt,
                        ]);
                    }
                }

                $pageToken = !empty($data['nextPageToken']) ? (string) $data['nextPageToken'] : null;
                if ($pageToken === null) {
                    break;
                }
            }
        } catch (Throwable $e) {
            // Biarkan halaman tetap tampil bila sinkronisasi opsional gagal
        }
    }

    private function getBearerToken(): ?string
    {
        $saPath = trim((string) env('QCUMBER_FIREBASE_SA_PATH', ''));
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
                    $tokenResp = Http::timeout(5)->post('https://oauth2.googleapis.com/token', [
                        'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                        'assertion' => $jwt,
                    ]);
                    if ($tokenResp->successful() && !empty($tokenResp->json('access_token'))) {
                        return (string) $tokenResp->json('access_token');
                    }
                }
            }
        }

        $fbEmail = trim((string) env('QCUMBER_FIREBASE_EMAIL', ''));
        $fbPass = (string) env('QCUMBER_FIREBASE_PASSWORD', '');
        $apiKey = trim((string) env('QCUMBER_FIREBASE_API_KEY', ''));
        if ($fbEmail !== '' && $fbPass !== '' && $apiKey !== '') {
            $authResp = Http::timeout(5)->post(
                'https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=' . urlencode($apiKey),
                [
                    'email' => $fbEmail,
                    'password' => $fbPass,
                    'returnSecureToken' => true,
                ]
            );
            if ($authResp->successful() && !empty($authResp->json('idToken'))) {
                return (string) $authResp->json('idToken');
            }
        }

        return null;
    }

    private function fieldString(array $fields, string $key): ?string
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
}
