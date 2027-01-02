<?php

namespace App\Services;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Throwable;

class AdminNotificationService
{
    public static function truncate(string $text, int $maxLen = 70): string
    {
        $clean = trim(preg_replace('/\s+/', ' ', $text) ?? '');
        if ($clean === '') {
            return '';
        }
        if (mb_strlen($clean) <= $maxLen) {
            return $clean;
        }
        return mb_substr($clean, 0, $maxLen) . '...';
    }

    public static function actorLabel(?string $username, ?string $name, ?string $uid): string
    {
        $uname = ltrim(trim((string) ($username ?? '')), '@');
        if ($uname !== '') {
            return $uname;
        }
        $cleanName = trim((string) ($name ?? ''));
        if ($cleanName !== '') {
            return $cleanName;
        }
        return trim((string) ($uid ?? 'pengguna'));
    }

    /**
     * @return array<int, array<string, mixed>>
     */
    public function fetch(Request $request, int $limit = 30, bool $useCache = false): array
    {
        $seen = $request->session()->get('notif_seen_keys', []);
        if (!is_array($seen)) {
            $seen = [];
        }
        $seenMap = array_flip($seen);

        if ($useCache) {
            $cacheKey = 'qcumber_admin_notif_items_' . $limit;
            $cached = Cache::get($cacheKey);
            if (is_array($cached)) {
                foreach ($cached as $idx => $item) {
                    $cached[$idx]['is_unread'] = !isset($seenMap[(string) ($item['key'] ?? '')]);
                }
                return $cached;
            }
        }

        $items = [];

        $perQueryLimit = ($limit > 0 && $limit < 15) ? $limit : 15;

        try {
            // 1. Notifikasi Like
            $likes = DB::select(
                "SELECT l.id, l.post_id, l.user_uid,
                        u.name AS actor_name, u.username AS actor_username,
                        CASE WHEN u.photo_url LIKE 'data:image/%' THEN '__data__' ELSE u.photo_url END AS actor_photo,
                        p.caption AS post_caption,
                        CASE WHEN p.image_url LIKE 'data:image/%' THEN '__data__' ELSE p.image_url END AS post_image,
                        p.created_at AS post_created_at,
                        COALESCE(ou.username, ou.name, p.user_uid) AS owner_label
                 FROM likes l
                 LEFT JOIN users u ON l.user_uid = u.uid
                 LEFT JOIN posts p ON l.post_id = p.id
                 LEFT JOIN users ou ON p.user_uid = ou.uid
                 ORDER BY l.id DESC
                 LIMIT {$perQueryLimit}"
            );
            foreach ($likes as $row) {
                $key = 'like_' . $row->id;
                $actor = self::actorLabel($row->actor_username, $row->actor_name, $row->user_uid);
                $owner = ltrim((string) ($row->owner_label ?? 'pengguna'), '@');
                $cap = self::truncate((string) ($row->post_caption ?? ''), 55);
                $quote = $cap !== '' ? ': "' . $cap . '"' : '.';
                $timeRaw = $row->post_created_at ?? null;

                $items[] = [
                    'key' => $key,
                    'type' => 'like',
                    'category' => 'activity',
                    'actor_name' => (string) ($row->actor_name ?: $actor),
                    'actor_handle' => $actor,
                    'actor_avatar' => QcumberMediaService::resolveMediaUrl($row->actor_photo ?? null, $request, 'user', $row->user_uid),
                    'action_text' => 'menyukai postingan ' . $owner . $quote,
                    'icon' => 'bi-heart-fill',
                    'icon_bg' => '#FCE9EA',
                    'icon_color' => '#C94A56',
                    'title' => $actor . ' menyukai postingan ' . $owner,
                    'message' => $cap !== '' ? '"' . $cap . '"' : 'Menyukai postingan',
                    'post_image' => QcumberMediaService::resolveMediaUrl($row->post_image ?? null, $request, 'post', $row->post_id),
                    'link' => route('posts.index'),
                    'route_key' => 'posts',
                    'created_at' => $timeRaw,
                    'relative_time' => QcumberMediaService::formatRelativeTime($timeRaw),
                    'timestamp' => !empty($timeRaw) ? (int) strtotime((string) $timeRaw) : 0,
                    'sort_weight' => 100000 + (int) $row->id,
                    'is_unread' => !isset($seenMap[$key]),
                    'is_urgent' => false,
                ];
            }

            // 2. Notifikasi Komentar
            $comments = DB::select(
                "SELECT c.id, c.post_id, c.user_uid, c.comment_text, c.created_at,
                        u.name AS actor_name, u.username AS actor_username,
                        CASE WHEN u.photo_url LIKE 'data:image/%' THEN '__data__' ELSE u.photo_url END AS actor_photo,
                        CASE WHEN p.image_url LIKE 'data:image/%' THEN '__data__' ELSE p.image_url END AS post_image,
                        COALESCE(ou.username, ou.name, p.user_uid) AS owner_label
                 FROM comments c
                 LEFT JOIN users u ON c.user_uid = u.uid
                 LEFT JOIN posts p ON c.post_id = p.id
                 LEFT JOIN users ou ON p.user_uid = ou.uid
                 ORDER BY c.created_at DESC, c.id DESC
                 LIMIT {$perQueryLimit}"
            );
            foreach ($comments as $row) {
                $key = 'comment_' . $row->id;
                $actor = self::actorLabel($row->actor_username, $row->actor_name, $row->user_uid);
                $owner = ltrim((string) ($row->owner_label ?? 'pengguna'), '@');
                $txt = self::truncate((string) ($row->comment_text ?? ''), 65);
                $timeRaw = $row->created_at ?? null;

                $items[] = [
                    'key' => $key,
                    'type' => 'comment',
                    'category' => 'activity',
                    'actor_name' => (string) ($row->actor_name ?: $actor),
                    'actor_handle' => $actor,
                    'actor_avatar' => QcumberMediaService::resolveMediaUrl($row->actor_photo ?? null, $request, 'user', $row->user_uid),
                    'action_text' => 'mengomentari postingan ' . $owner . ': "' . $txt . '"',
                    'icon' => 'bi-chat-dots-fill',
                    'icon_bg' => '#E3F2EF',
                    'icon_color' => '#2C7769',
                    'title' => $actor . ' berkomentar pada ' . $owner,
                    'message' => '"' . $txt . '"',
                    'post_image' => QcumberMediaService::resolveMediaUrl($row->post_image ?? null, $request, 'post', $row->post_id),
                    'link' => route('posts.index'),
                    'route_key' => 'posts',
                    'created_at' => $timeRaw,
                    'relative_time' => QcumberMediaService::formatRelativeTime($timeRaw),
                    'timestamp' => !empty($timeRaw) ? (int) strtotime((string) $timeRaw) : 0,
                    'sort_weight' => (int) ($row->id ?? 0),
                    'is_unread' => !isset($seenMap[$key]),
                    'is_urgent' => false,
                ];
            }

            // 3. Notifikasi Laporan Masalah
            $reports = DB::select(
                "SELECT r.id, r.user_uid, r.category, r.description, r.status, r.created_at,
                        u.name AS actor_name, u.username AS actor_username,
                        CASE WHEN u.photo_url LIKE 'data:image/%' THEN '__data__' ELSE u.photo_url END AS actor_photo
                 FROM reports r
                 LEFT JOIN users u ON r.user_uid = u.uid
                 ORDER BY r.created_at DESC, r.id DESC
                 LIMIT {$perQueryLimit}"
            );
            foreach ($reports as $row) {
                $status = (string) ($row->status ?? 'Pending');
                $key = 'report_' . $row->id . '_' . $status;
                $actor = self::actorLabel($row->actor_username, $row->actor_name, $row->user_uid);
                $cat = (string) ($row->category ?: 'Umum');
                $desc = self::truncate((string) ($row->description ?? ''), 65);
                $timeRaw = $row->created_at ?? null;

                $items[] = [
                    'key' => $key,
                    'type' => 'report',
                    'category' => 'report',
                    'actor_name' => (string) ($row->actor_name ?: $actor),
                    'actor_handle' => $actor,
                    'actor_avatar' => QcumberMediaService::resolveMediaUrl($row->actor_photo ?? null, $request, 'user', $row->user_uid),
                    'action_text' => 'melaporkan masalah "' . $cat . '" (' . $status . '): "' . $desc . '"',
                    'icon' => 'bi-flag-fill',
                    'icon_bg' => $status === 'Pending' ? '#FDF3DC' : '#E9F5E2',
                    'icon_color' => $status === 'Pending' ? '#B47814' : '#165540',
                    'title' => 'Laporan ' . $cat . ' (' . $status . ')',
                    'message' => $actor . ' — ' . $desc,
                    'post_image' => null,
                    'link' => route('reports.index'),
                    'route_key' => 'reports',
                    'created_at' => $timeRaw,
                    'relative_time' => QcumberMediaService::formatRelativeTime($timeRaw),
                    'timestamp' => !empty($timeRaw) ? (int) strtotime((string) $timeRaw) : 0,
                    'sort_weight' => (int) ($row->id ?? 0),
                    'is_unread' => !isset($seenMap[$key]),
                    'is_urgent' => ($status === 'Pending'),
                ];
            }

            // 4. Notifikasi Postingan Baru
            $posts = DB::select(
                "SELECT p.id, p.user_uid, p.caption,
                        CASE WHEN p.image_url LIKE 'data:image/%' THEN '__data__' ELSE p.image_url END AS image_url,
                        p.location_name, p.created_at,
                        u.name AS actor_name, u.username AS actor_username,
                        CASE WHEN u.photo_url LIKE 'data:image/%' THEN '__data__' ELSE u.photo_url END AS actor_photo
                 FROM posts p
                 LEFT JOIN users u ON p.user_uid = u.uid
                 ORDER BY p.created_at DESC, p.id DESC
                 LIMIT {$perQueryLimit}"
            );
            foreach ($posts as $row) {
                $key = 'post_' . $row->id;
                $actor = self::actorLabel($row->actor_username, $row->actor_name, $row->user_uid);
                $cap = self::truncate((string) ($row->caption ?? ''), 60);
                $loc = trim((string) ($row->location_name ?? ''));
                $actionText = $cap !== ''
                    ? 'mengunggah postingan baru: "' . $cap . '"'
                    : ($loc !== '' ? 'mengunggah postingan baru di ' . $loc . '.' : 'mengunggah postingan baru.');
                $timeRaw = $row->created_at ?? null;

                $items[] = [
                    'key' => $key,
                    'type' => 'post',
                    'category' => 'activity',
                    'actor_name' => (string) ($row->actor_name ?: $actor),
                    'actor_handle' => $actor,
                    'actor_avatar' => QcumberMediaService::resolveMediaUrl($row->actor_photo ?? null, $request, 'user', $row->user_uid),
                    'action_text' => $actionText,
                    'icon' => 'bi-image-fill',
                    'icon_bg' => '#E3F2EF',
                    'icon_color' => '#2C7769',
                    'title' => $actor . ' membuat postingan baru',
                    'message' => $cap !== '' ? '"' . $cap . '"' : $actionText,
                    'post_image' => QcumberMediaService::resolveMediaUrl($row->image_url ?? null, $request, 'post', $row->id),
                    'link' => route('posts.index'),
                    'route_key' => 'posts',
                    'created_at' => $timeRaw,
                    'relative_time' => QcumberMediaService::formatRelativeTime($timeRaw),
                    'timestamp' => !empty($timeRaw) ? (int) strtotime((string) $timeRaw) : 0,
                    'sort_weight' => (int) ($row->id ?? 0),
                    'is_unread' => !isset($seenMap[$key]),
                    'is_urgent' => false,
                ];
            }

            // 5. Notifikasi Pengguna Baru
            $users = DB::select(
                "SELECT uid, name, username,
                        CASE WHEN photo_url LIKE 'data:image/%' THEN '__data__' ELSE photo_url END AS photo_url,
                        created_at FROM users ORDER BY created_at DESC LIMIT {$perQueryLimit}"
            );
            foreach ($users as $row) {
                $key = 'user_' . ($row->uid ?? '');
                $actor = self::actorLabel($row->username, $row->name, $row->uid);
                $timeRaw = $row->created_at ?? null;

                $items[] = [
                    'key' => $key,
                    'type' => 'user',
                    'category' => 'activity',
                    'actor_name' => (string) ($row->name ?: $actor),
                    'actor_handle' => $actor,
                    'actor_avatar' => QcumberMediaService::resolveMediaUrl($row->photo_url ?? null, $request, 'user', $row->uid),
                    'action_text' => 'mendaftar akun baru di Qcumber.',
                    'icon' => 'bi-person-plus-fill',
                    'icon_bg' => '#E9F5E2',
                    'icon_color' => '#165540',
                    'title' => 'Pengguna Baru: ' . ($row->name ?? $actor),
                    'message' => '@' . $actor . ' mendaftar di Qcumber',
                    'post_image' => null,
                    'link' => route('users.index'),
                    'route_key' => 'users',
                    'created_at' => $timeRaw,
                    'relative_time' => QcumberMediaService::formatRelativeTime($timeRaw),
                    'timestamp' => !empty($timeRaw) ? (int) strtotime((string) $timeRaw) : 0,
                    'sort_weight' => 0,
                    'is_unread' => !isset($seenMap[$key]),
                    'is_urgent' => false,
                ];
            }
        } catch (Throwable $e) {
            return [];
        }

        usort($items, static function (array $a, array $b): int {
            if ($a['timestamp'] !== $b['timestamp']) {
                return $b['timestamp'] <=> $a['timestamp'];
            }
            if ($a['sort_weight'] !== $b['sort_weight']) {
                return $b['sort_weight'] <=> $a['sort_weight'];
            }
            return strcmp((string) $b['key'], (string) $a['key']);
        });

        if ($limit > 0 && count($items) > $limit) {
            $items = array_slice($items, 0, $limit);
        }

        if ($useCache) {
            Cache::put('qcumber_admin_notif_items_' . $limit, $items, 45);
        }

        return $items;
    }

    public function markAllRead(Request $request): void
    {
        $items = $this->fetch($request, 60);
        $seen = $request->session()->get('notif_seen_keys', []);
        if (!is_array($seen)) {
            $seen = [];
        }
        foreach ($items as $item) {
            $seen[] = (string) $item['key'];
        }
        $seen = array_values(array_unique($seen));
        if (count($seen) > 300) {
            $seen = array_slice($seen, -300);
        }
        $request->session()->put('notif_seen_keys', $seen);
    }

    public function markSingleRead(Request $request, string $key): void
    {
        if ($key === '') {
            return;
        }
        $seen = $request->session()->get('notif_seen_keys', []);
        if (!is_array($seen)) {
            $seen = [];
        }
        if (!in_array($key, $seen, true)) {
            $seen[] = $key;
            if (count($seen) > 300) {
                $seen = array_slice($seen, -300);
            }
            $request->session()->put('notif_seen_keys', $seen);
        }
    }
}
