<?php

namespace App\Services;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Schema;
use Throwable;

class FirebaseUserSyncService
{
    private const DEFAULT_WEB_API_KEY = 'AIzaSyDd-0-Nsb417tSdBfk93cnP3cFHkYJKXq8';

    public function isConfigured(): bool
    {
        if ($this->findServiceAccount() !== null) {
            return true;
        }
        $fbEmail = trim((string) env('QCUMBER_FIREBASE_EMAIL', ''));
        $fbPass = (string) env('QCUMBER_FIREBASE_PASSWORD', '');
        return $fbEmail !== '' && $fbPass !== '';
    }

    public function sync(Request $request, bool $force = false): bool
    {
        $lastSync = (int) $request->session()->get('qcumber_fb_sync_at', 0);
        if (!$force && (time() - $lastSync) < 20) {
            return (bool) $request->session()->get('qcumber_fb_sync_ok', false);
        }

        $token = $this->getBearerToken();
        if ($token === null) {
            $request->session()->put('qcumber_fb_sync_ok', false);
            $request->session()->put(
                'qcumber_fb_sync_note',
                'Kredensial Firebase belum dikonfigurasi di .env atau firebase-service-account.json.'
            );
            return false;
        }

        $request->session()->put('qcumber_fb_sync_at', time());

        try {
            $this->ensureMySqlSchema($request);

            $projectId = trim((string) env('QCUMBER_FIREBASE_PROJECT_ID', 'qcumber-508fa'));
            $dbBase = 'https://firestore.googleapis.com/v1/projects/' . rawurlencode($projectId) . '/databases/(default)/documents';

            // 1. Sync USERS
            $userDocs = $this->fetchAllDocuments($dbBase . '/users', $token);
            if ($userDocs !== null) {
                $firestoreUids = [];
                foreach ($userDocs as $doc) {
                    $fields = $doc['fields'] ?? null;
                    if (!is_array($fields)) {
                        continue;
                    }
                    $uid = $this->fieldString($fields, 'uid') ?? $this->docIdFromName($doc['name'] ?? '');
                    if ($uid === null || $uid === '') {
                        continue;
                    }
                    $firestoreUids[] = $uid;

                    $email = $this->fieldString($fields, 'email');
                    if ($email === null || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
                        $email = substr(preg_replace('/[^a-zA-Z0-9._-]/', '_', $uid), 0, 100) . '@qcumber.app';
                    }
                    $name = $this->fieldString($fields, 'name') ?? explode('@', $email)[0];
                    $username = $this->fieldString($fields, 'username') ?? '@' . preg_replace('/\s+/', '', strtolower($name));
                    $photoUrl = $this->fieldString($fields, 'photoUrl') ?? $this->fieldString($fields, 'photo_url');
                    $bio = $this->fieldString($fields, 'bio');
                    $fcmToken = $this->fieldString($fields, 'fcmToken') ?? $this->fieldString($fields, 'fcm_token');
                    $createdAt = $this->parseDateTime(
                        $this->fieldString($fields, 'createdAt') ?? ($doc['createTime'] ?? null)
                    );

                    $payload = [
                        'name' => $name,
                        'username' => $username,
                        'email' => $email,
                        'photo_url' => $photoUrl,
                        'bio' => $bio,
                        'fcm_token' => $fcmToken,
                    ];

                    if (DB::table('users')->where('uid', $uid)->exists()) {
                        DB::table('users')->where('uid', $uid)->update($payload);
                    } else {
                        DB::table('users')->insertOrIgnore(array_merge($payload, [
                            'uid' => $uid,
                            'created_at' => $createdAt,
                        ]));
                    }
                }

                // Hapus user contoh / yang sudah dihapus dari Firestore agar data sama persis
                if (!empty($firestoreUids)) {
                    DB::table('users')->whereNotIn('uid', $firestoreUids)->delete();
                } else {
                    DB::table('users')->where('uid', 'like', 'uid\_%')->delete();
                }
            }

            // 2. Sync POSTS + LIKES + COMMENTS
            $postDocs = $this->fetchAllDocuments($dbBase . '/posts', $token);
            if ($postDocs !== null) {
                $syncedFirebasePostIds = [];

                foreach ($postDocs as $doc) {
                    $fields = $doc['fields'] ?? null;
                    if (!is_array($fields)) {
                        continue;
                    }
                    $fbPostId = $this->docIdFromName($doc['name'] ?? '');
                    if ($fbPostId === null || $fbPostId === '') {
                        continue;
                    }
                    $syncedFirebasePostIds[] = $fbPostId;

                    $ownerUid = $this->fieldString($fields, 'ownerUid') ?? $this->fieldString($fields, 'userUid');
                    if ($ownerUid === null || $ownerUid === '') {
                        continue;
                    }
                    $authorName = $this->fieldString($fields, 'username') ?? 'Pengguna';
                    $authorAvatar = $this->fieldString($fields, 'userAvatarUrl');
                    $this->ensureUserExists($ownerUid, $authorName, $authorAvatar);

                    $caption = $this->fieldString($fields, 'caption') ?? '';
                    $imageUrl = $this->fieldString($fields, 'imageUrl') ?? $this->fieldString($fields, 'image_url');
                    $locationName = $this->fieldString($fields, 'locationName') ?? $this->fieldString($fields, 'location');
                    $latitude = $this->fieldNumber($fields, 'latitude');
                    $longitude = $this->fieldNumber($fields, 'longitude');
                    $createdAt = $this->parseDateTime(
                        $this->fieldString($fields, 'createdAt') ?? ($doc['createTime'] ?? null)
                    );

                    $existingPost = DB::table('posts')->where('firebase_id', $fbPostId)->first();
                    $postPayload = [
                        'user_uid' => $ownerUid,
                        'caption' => $caption,
                        'image_url' => $imageUrl,
                        'location_name' => $locationName,
                        'latitude' => $latitude,
                        'longitude' => $longitude,
                    ];

                    if ($existingPost) {
                        DB::table('posts')->where('id', $existingPost->id)->update($postPayload);
                        $mysqlPostId = (int) $existingPost->id;
                    } else {
                        $mysqlPostId = (int) DB::table('posts')->insertGetId(array_merge($postPayload, [
                            'firebase_id' => $fbPostId,
                            'created_at' => $createdAt,
                        ]));
                    }

                    // Sync subcollection likes
                    $likeDocs = $this->fetchAllDocuments($dbBase . '/posts/' . rawurlencode($fbPostId) . '/likes', $token);
                    if ($likeDocs !== null) {
                        DB::table('likes')->where('post_id', $mysqlPostId)->delete();
                        foreach ($likeDocs as $ld) {
                            $lFields = $ld['fields'] ?? [];
                            $likerUid = $this->fieldString(is_array($lFields) ? $lFields : [], 'uid')
                                ?? $this->docIdFromName($ld['name'] ?? '');
                            if ($likerUid !== null && $likerUid !== '') {
                                $this->ensureUserExists($likerUid, 'Pengguna');
                                DB::table('likes')->insertOrIgnore([
                                    'post_id' => $mysqlPostId,
                                    'user_uid' => $likerUid,
                                ]);
                            }
                        }
                    }

                    // Sync subcollection comments
                    $commentDocs = $this->fetchAllDocuments($dbBase . '/posts/' . rawurlencode($fbPostId) . '/comments', $token);
                    if ($commentDocs !== null) {
                        DB::table('comments')->where('post_id', $mysqlPostId)->delete();
                        foreach ($commentDocs as $cd) {
                            $cFields = $cd['fields'] ?? [];
                            if (!is_array($cFields)) {
                                continue;
                            }
                            $cUid = $this->fieldString($cFields, 'userUid');
                            $cName = $this->fieldString($cFields, 'username') ?? 'Pengguna';
                            $cAvatar = $this->fieldString($cFields, 'userAvatarUrl');
                            $cText = $this->fieldString($cFields, 'commentText') ?? '';
                            $cTime = $this->parseDateTime(
                                $this->fieldString($cFields, 'createdAt') ?? ($cd['createTime'] ?? null)
                            );
                            if ($cUid === null || $cUid === '' || $cText === '') {
                                continue;
                            }
                            $this->ensureUserExists($cUid, $cName, $cAvatar);
                            DB::table('comments')->insert([
                                'post_id' => $mysqlPostId,
                                'user_uid' => $cUid,
                                'firebase_id' => $this->docIdFromName($cd['name'] ?? ''),
                                'comment_text' => $cText,
                                'created_at' => $cTime,
                            ]);
                        }
                    }
                }

                // Hapus postingan contoh / yang sudah terhapus di Firestore
                if (!empty($syncedFirebasePostIds)) {
                    DB::table('posts')
                        ->whereNull('firebase_id')
                        ->orWhereNotIn('firebase_id', $syncedFirebasePostIds)
                        ->delete();
                } else {
                    DB::table('posts')->delete();
                }
            }

            // 3. Sync STORIES
            $storyDocs = $this->fetchAllDocuments($dbBase . '/stories', $token);
            if ($storyDocs !== null) {
                $syncedStoryIds = [];
                foreach ($storyDocs as $doc) {
                    $fields = $doc['fields'] ?? null;
                    if (!is_array($fields)) {
                        continue;
                    }
                    $fbStoryId = $this->docIdFromName($doc['name'] ?? '');
                    $ownerUid = $this->fieldString($fields, 'ownerUid') ?? $this->fieldString($fields, 'userUid');
                    $imageUrl = $this->fieldString($fields, 'imageUrl') ?? '';
                    if ($fbStoryId === null || $fbStoryId === '' || $ownerUid === null || $ownerUid === '' || $imageUrl === '') {
                        continue;
                    }
                    $syncedStoryIds[] = $fbStoryId;
                    $authorName = $this->fieldString($fields, 'username') ?? 'Pengguna';
                    $authorAvatar = $this->fieldString($fields, 'userAvatarUrl');
                    $this->ensureUserExists($ownerUid, $authorName, $authorAvatar);

                    $caption = $this->fieldString($fields, 'caption');
                    $createdAt = $this->parseDateTime(
                        $this->fieldString($fields, 'createdAt') ?? ($doc['createTime'] ?? null)
                    );
                    $expiresRaw = $this->fieldString($fields, 'expiresAt');
                    $expiresAt = $expiresRaw ? $this->parseDateTime($expiresRaw) : null;

                    if (DB::table('stories')->where('firebase_id', $fbStoryId)->exists()) {
                        DB::table('stories')->where('firebase_id', $fbStoryId)->update([
                            'user_uid' => $ownerUid,
                            'image_url' => $imageUrl,
                            'caption' => $caption,
                            'expires_at' => $expiresAt,
                        ]);
                    } else {
                        DB::table('stories')->insertOrIgnore([
                            'firebase_id' => $fbStoryId,
                            'user_uid' => $ownerUid,
                            'image_url' => $imageUrl,
                            'caption' => $caption,
                            'created_at' => $createdAt,
                            'expires_at' => $expiresAt,
                        ]);
                    }
                }

                if (!empty($syncedStoryIds)) {
                    DB::table('stories')
                        ->whereNull('firebase_id')
                        ->orWhereNotIn('firebase_id', $syncedStoryIds)
                        ->delete();
                } else {
                    DB::table('stories')->delete();
                }
            }

            // Hapus report dummy (uid_*) jika masih ada
            DB::table('reports')->where('user_uid', 'like', 'uid\_%')->delete();

            $request->session()->put('qcumber_fb_sync_ok', true);
            $request->session()->put(
                'qcumber_fb_sync_note',
                'Tersinkron langsung dengan Cloud Firestore pada ' . date('H:i:s')
            );
            return true;
        } catch (Throwable $e) {
            $request->session()->put('qcumber_fb_sync_ok', false);
            $request->session()->put('qcumber_fb_sync_note', 'Gagal sinkronisasi Firestore: ' . $e->getMessage());
            return false;
        }
    }

    public function deleteFirestoreDocument(string $collection, ?string $firebaseId): void
    {
        $id = trim((string) ($firebaseId ?? ''));
        if ($id === '') {
            return;
        }
        $token = $this->getBearerToken();
        if ($token === null) {
            return;
        }
        $projectId = trim((string) env('QCUMBER_FIREBASE_PROJECT_ID', 'qcumber-508fa'));
        $url = 'https://firestore.googleapis.com/v1/projects/' . rawurlencode($projectId)
            . '/databases/(default)/documents/' . rawurlencode($collection) . '/' . rawurlencode($id);
        try {
            Http::timeout(5)->withToken($token)->delete($url);
        } catch (Throwable) {
            // Non-blocking
        }
    }

    public function verifyEmailPassword(string $email, string $password): ?string
    {
        $apiKey = trim((string) env('QCUMBER_FIREBASE_API_KEY', self::DEFAULT_WEB_API_KEY));
        if ($apiKey === '') {
            $apiKey = self::DEFAULT_WEB_API_KEY;
        }

        try {
            $resp = Http::timeout(6)->post(
                'https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=' . urlencode($apiKey),
                [
                    'email' => $email,
                    'password' => $password,
                    'returnSecureToken' => true,
                ]
            );
            if ($resp->successful() && !empty($resp->json('idToken'))) {
                return (string) $resp->json('idToken');
            }
            return null;
        } catch (Throwable) {
            return null;
        }
    }

    private function ensureMySqlSchema(Request $request): void
    {
        if ($request->session()->get('qcumber_schema_upgraded') === true) {
            return;
        }

        try {
            DB::statement('ALTER TABLE `users` MODIFY `photo_url` MEDIUMTEXT NULL');
            DB::statement('ALTER TABLE `posts` MODIFY `image_url` MEDIUMTEXT NULL');
            DB::statement('ALTER TABLE `stories` MODIFY `image_url` MEDIUMTEXT NOT NULL');

            if (!Schema::hasColumn('posts', 'firebase_id')) {
                DB::statement('ALTER TABLE `posts` ADD COLUMN `firebase_id` VARCHAR(128) NULL UNIQUE AFTER `id`');
            }
            if (!Schema::hasColumn('stories', 'firebase_id')) {
                DB::statement('ALTER TABLE `stories` ADD COLUMN `firebase_id` VARCHAR(128) NULL UNIQUE AFTER `id`');
            }
            if (!Schema::hasColumn('comments', 'firebase_id')) {
                DB::statement('ALTER TABLE `comments` ADD COLUMN `firebase_id` VARCHAR(128) NULL AFTER `id`');
            }
            $request->session()->put('qcumber_schema_upgraded', true);
        } catch (Throwable) {
            // Abaikan jika SQLite (unit test) atau izin DDL tidak diperlukan
        }
    }

    private function ensureUserExists(string $uid, string $name, ?string $avatar = null): void
    {
        if (DB::table('users')->where('uid', $uid)->exists()) {
            return;
        }
        $cleanName = trim($name) !== '' ? trim($name) : 'Pengguna';
        $handle = '@' . (preg_replace('/\s+/', '', strtolower($cleanName)) ?: 'user');
        $safeUid = preg_replace('/[^a-zA-Z0-9._-]/', '_', $uid);
        DB::table('users')->insertOrIgnore([
            'uid' => $uid,
            'name' => $cleanName,
            'username' => $handle,
            'email' => substr($safeUid, 0, 95) . '@qcumber.app',
            'photo_url' => $avatar,
            'created_at' => date('Y-m-d H:i:s'),
        ]);
    }

    /**
     * @return array<int, array<string, mixed>>|null
     */
    private function fetchAllDocuments(string $url, string $token): ?array
    {
        $all = [];
        $pageToken = null;
        for ($page = 0; $page < 10; $page++) {
            $params = ['pageSize' => 100];
            if ($pageToken !== null) {
                $params['pageToken'] = $pageToken;
            }
            $resp = Http::timeout(8)->withToken($token)->get($url, $params);
            if (!$resp->successful()) {
                return $page === 0 ? null : $all;
            }
            $data = $resp->json();
            if (!is_array($data)) {
                break;
            }
            if (!empty($data['documents']) && is_array($data['documents'])) {
                foreach ($data['documents'] as $doc) {
                    if (is_array($doc)) {
                        $all[] = $doc;
                    }
                }
            }
            $pageToken = !empty($data['nextPageToken']) ? (string) $data['nextPageToken'] : null;
            if ($pageToken === null) {
                break;
            }
        }
        return $all;
    }

    private function findServiceAccount(): ?array
    {
        $candidates = [];
        $envPath = trim((string) env('QCUMBER_FIREBASE_SA_PATH', ''));
        if ($envPath !== '') {
            $candidates[] = $envPath;
        }
        $candidates[] = storage_path('app/firebase-service-account.json');
        $apiConfigDir = dirname(base_path()) . DIRECTORY_SEPARATOR . 'qcumber-api' . DIRECTORY_SEPARATOR . 'config';
        $candidates[] = $apiConfigDir . DIRECTORY_SEPARATOR . 'firebase-service-account.json';
        $glob = glob($apiConfigDir . DIRECTORY_SEPARATOR . '*firebase-adminsdk*.json');
        if (is_array($glob)) {
            foreach ($glob as $g) {
                $candidates[] = $g;
            }
        }

        foreach ($candidates as $path) {
            if (!is_string($path) || $path === '' || !is_file($path)) {
                continue;
            }
            $sa = json_decode((string) file_get_contents($path), true);
            if (is_array($sa) && !empty($sa['client_email']) && !empty($sa['private_key'])) {
                return $sa;
            }
        }
        return null;
    }

    private function getBearerToken(): ?string
    {
        $sa = $this->findServiceAccount();
        if ($sa !== null && function_exists('openssl_sign')) {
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
                $tokenResp = Http::timeout(6)->post('https://oauth2.googleapis.com/token', [
                    'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                    'assertion' => $jwt,
                ]);
                if ($tokenResp->successful() && !empty($tokenResp->json('access_token'))) {
                    return (string) $tokenResp->json('access_token');
                }
            }
        }

        $fbEmail = trim((string) env('QCUMBER_FIREBASE_EMAIL', ''));
        $fbPass = (string) env('QCUMBER_FIREBASE_PASSWORD', '');
        if ($fbEmail !== '' && $fbPass !== '') {
            return $this->verifyEmailPassword($fbEmail, $fbPass);
        }

        return null;
    }

    private function docIdFromName(string $name): ?string
    {
        $parts = explode('/', $name);
        $last = end($parts);
        return $last !== false && trim($last) !== '' ? trim($last) : null;
    }

    private function parseDateTime(?string $raw): string
    {
        if ($raw !== null && trim($raw) !== '') {
            $ts = strtotime($raw);
            if ($ts !== false) {
                return date('Y-m-d H:i:s', $ts);
            }
        }
        return date('Y-m-d H:i:s');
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

    private function fieldNumber(array $fields, string $key): ?float
    {
        if (!isset($fields[$key]) || !is_array($fields[$key])) {
            return null;
        }
        $val = $fields[$key];
        if (isset($val['doubleValue'])) {
            return (float) $val['doubleValue'];
        }
        if (isset($val['integerValue'])) {
            return (float) $val['integerValue'];
        }
        return null;
    }
}
