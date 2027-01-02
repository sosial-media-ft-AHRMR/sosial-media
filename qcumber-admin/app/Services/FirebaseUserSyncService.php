<?php

namespace App\Services;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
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

    public function needsBackgroundSync(): bool
    {
        return $this->isConfigured() && !Cache::has('qcumber_fb_auto_synced');
    }

    public function sync(Request $request, bool $force = false): bool
    {
        if (!$force && Cache::has('qcumber_fb_auto_synced')) {
            return (bool) Cache::get('qcumber_fb_sync_ok', true);
        }

        $token = $this->getBearerToken($force);
        if ($token === null) {
            $request->session()->put('qcumber_fb_sync_ok', false);
            $request->session()->put(
                'qcumber_fb_sync_note',
                'Kredensial Firebase belum dikonfigurasi di .env atau firebase-service-account.json.'
            );
            return false;
        }

        // Tandai cooldown 180 detik agar request paralel tidak menumpuk
        Cache::put('qcumber_fb_auto_synced', time(), 180);

        try {
            $this->ensureMySqlSchema();

            $projectId = trim((string) env('QCUMBER_FIREBASE_PROJECT_ID', 'qcumber-508fa'));
            $dbBase = 'https://firestore.googleapis.com/v1/projects/' . rawurlencode($projectId) . '/databases/(default)/documents';

            // Ambil users, posts, stories secara PARALEL (1 round-trip)
            $topResponses = Http::pool(fn ($pool) => [
                $pool->as('users')->timeout(8)->withToken($token)->get($dbBase . '/users', ['pageSize' => 100]),
                $pool->as('posts')->timeout(8)->withToken($token)->get($dbBase . '/posts', ['pageSize' => 100]),
                $pool->as('stories')->timeout(8)->withToken($token)->get($dbBase . '/stories', ['pageSize' => 100]),
            ]);

            $userDocs = $this->extractPooledDocuments($topResponses['users'] ?? null, $dbBase . '/users', $token);
            $postDocs = $this->extractPooledDocuments($topResponses['posts'] ?? null, $dbBase . '/posts', $token);
            $storyDocs = $this->extractPooledDocuments($topResponses['stories'] ?? null, $dbBase . '/stories', $token);

            // 1. Sync USERS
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

                if (!empty($firestoreUids)) {
                    DB::table('users')->whereNotIn('uid', $firestoreUids)->delete();
                } else {
                    DB::table('users')->where('uid', 'like', 'uid\_%')->delete();
                }
            }

            // 2. Sync POSTS + ambil LIKES & COMMENTS secara PARALEL
            if ($postDocs !== null) {
                $syncedFirebasePostIds = [];
                $postIdMap = [];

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
                    $postIdMap[$fbPostId] = $mysqlPostId;
                }

                // Pool paralel untuk semua likes & comments sekaligus
                if (!empty($postIdMap)) {
                    $subResponses = Http::pool(function ($pool) use ($postIdMap, $dbBase, $token) {
                        $reqs = [];
                        foreach ($postIdMap as $fbPostId => $mysqlPostId) {
                            $reqs[] = $pool->as('likes_' . $fbPostId)
                                ->timeout(6)
                                ->withToken($token)
                                ->get($dbBase . '/posts/' . rawurlencode($fbPostId) . '/likes', ['pageSize' => 100]);
                            $reqs[] = $pool->as('comments_' . $fbPostId)
                                ->timeout(6)
                                ->withToken($token)
                                ->get($dbBase . '/posts/' . rawurlencode($fbPostId) . '/comments', ['pageSize' => 100]);
                        }
                        return $reqs;
                    });

                    foreach ($postIdMap as $fbPostId => $mysqlPostId) {
                        $likeDocs = $this->extractPooledDocuments(
                            $subResponses['likes_' . $fbPostId] ?? null,
                            $dbBase . '/posts/' . rawurlencode($fbPostId) . '/likes',
                            $token
                        );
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

                        $commentDocs = $this->extractPooledDocuments(
                            $subResponses['comments_' . $fbPostId] ?? null,
                            $dbBase . '/posts/' . rawurlencode($fbPostId) . '/comments',
                            $token
                        );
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
                }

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

            DB::table('reports')->where('user_uid', 'like', 'uid\_%')->delete();

            self::forgetHeaderCache();
            Cache::put('qcumber_fb_sync_ok', true, 3600);
            $note = 'Tersinkron langsung dengan Cloud Firestore pada ' . date('H:i:s');
            $request->session()->put('qcumber_fb_sync_ok', true);
            $request->session()->put('qcumber_fb_sync_note', $note);
            return true;
        } catch (Throwable $e) {
            Cache::put('qcumber_fb_sync_ok', false, 300);
            $request->session()->put('qcumber_fb_sync_ok', false);
            $request->session()->put('qcumber_fb_sync_note', 'Gagal sinkronisasi Firestore: ' . $e->getMessage());
            return false;
        }
    }

    public static function forgetHeaderCache(): void
    {
        Cache::forget('qcumber_admin_nav_meta');
        Cache::forget('qcumber_admin_notif_items_8');
        Cache::forget('qcumber_admin_notif_items_15');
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

    private function ensureMySqlSchema(): void
    {
        if (Cache::has('qcumber_schema_upgraded_v1')) {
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
            Cache::put('qcumber_schema_upgraded_v1', true, 86400);
        } catch (Throwable) {
            // Abaikan jika SQLite (unit test)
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
    private function extractPooledDocuments(mixed $resp, string $url, string $token): ?array
    {
        if ($resp === null || $resp instanceof Throwable || !method_exists($resp, 'successful') || !$resp->successful()) {
            return null;
        }
        $all = [];
        $data = $resp->json();
        if (!is_array($data)) {
            return null;
        }
        if (!empty($data['documents']) && is_array($data['documents'])) {
            foreach ($data['documents'] as $doc) {
                if (is_array($doc)) {
                    $all[] = $doc;
                }
            }
        }
        $pageToken = !empty($data['nextPageToken']) ? (string) $data['nextPageToken'] : null;
        for ($page = 1; $page < 10 && $pageToken !== null; $page++) {
            $nextResp = Http::timeout(8)->withToken($token)->get($url, [
                'pageSize' => 100,
                'pageToken' => $pageToken,
            ]);
            if (!$nextResp->successful()) {
                break;
            }
            $nextData = $nextResp->json();
            if (!is_array($nextData)) {
                break;
            }
            if (!empty($nextData['documents']) && is_array($nextData['documents'])) {
                foreach ($nextData['documents'] as $doc) {
                    if (is_array($doc)) {
                        $all[] = $doc;
                    }
                }
            }
            $pageToken = !empty($nextData['nextPageToken']) ? (string) $nextData['nextPageToken'] : null;
        }
        return $all;
    }

    private function findServiceAccount(): ?array
    {
        $rawJson = trim((string) env('QCUMBER_FIREBASE_SA_JSON', ''));
        if ($rawJson !== '') {
            $decoded = json_decode($rawJson, true);
            if (!is_array($decoded)) {
                $b64Decoded = base64_decode($rawJson, true);
                if (is_string($b64Decoded)) {
                    $decoded = json_decode($b64Decoded, true);
                }
            }
            if (is_array($decoded) && !empty($decoded['client_email']) && !empty($decoded['private_key'])) {
                return $decoded;
            }
        }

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

    private function getBearerToken(bool $forceRefresh = false): ?string
    {
        if (!$forceRefresh) {
            $cached = Cache::get('qcumber_fb_oauth_token');
            if (is_string($cached) && $cached !== '') {
                return $cached;
            }
        }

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
                    $tok = (string) $tokenResp->json('access_token');
                    Cache::put('qcumber_fb_oauth_token', $tok, 3000);
                    return $tok;
                }
            }
        }

        $fbEmail = trim((string) env('QCUMBER_FIREBASE_EMAIL', ''));
        $fbPass = (string) env('QCUMBER_FIREBASE_PASSWORD', '');
        if ($fbEmail !== '' && $fbPass !== '') {
            $tok = $this->verifyEmailPassword($fbEmail, $fbPass);
            if ($tok !== null) {
                Cache::put('qcumber_fb_oauth_token', $tok, 2700);
                return $tok;
            }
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
