<?php
/**
 * Helper notifikasi Admin Qcumber.
 * Mengambil aktivitas terbaru (reports, likes, comments, posts, users)
 * beserta avatar akun, pratinjau foto postingan, dan pelacakan status dibaca.
 */

/**
 * Memotong teks panjang secara rapi untuk ringkasan notifikasi.
 */
function notif_truncate(string $text, int $maxLen = 70): string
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

/**
 * Menghasilkan label akun (utamakan username tanpa @ ganda, fallback ke nama).
 */
function notif_actor_label(?string $username, ?string $name, ?string $uid): string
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
 * Mengambil daftar notifikasi terbaru dari database db_qcumber.
 *
 * @return array<int, array<string, mixed>>
 */
function fetch_admin_notifications(?mysqli $conn, int $limit = 30): array
{
    if (!$conn) {
        return [];
    }

    $items = [];
    $seen = $_SESSION['notif_seen_keys'] ?? [];
    if (!is_array($seen)) {
        $seen = [];
    }
    $seenMap = array_flip($seen);

    // 1. Notifikasi Like pada Postingan
    $resLikes = @mysqli_query(
        $conn,
        "SELECT l.id, l.post_id, l.user_uid,
                u.name AS actor_name, u.username AS actor_username, u.photo_url AS actor_photo,
                p.caption AS post_caption, p.image_url AS post_image, p.created_at AS post_created_at,
                COALESCE(ou.username, ou.name, p.user_uid) AS owner_label
         FROM likes l
         LEFT JOIN users u ON l.user_uid = u.uid
         LEFT JOIN posts p ON l.post_id = p.id
         LEFT JOIN users ou ON p.user_uid = ou.uid
         ORDER BY l.id DESC
         LIMIT 15"
    );
    if ($resLikes) {
        while ($row = mysqli_fetch_assoc($resLikes)) {
            $key = 'like_' . $row['id'];
            $actor = notif_actor_label($row['actor_username'] ?? null, $row['actor_name'] ?? null, $row['user_uid'] ?? null);
            $owner = ltrim((string) ($row['owner_label'] ?? 'pengguna'), '@');
            $cap = notif_truncate((string) ($row['post_caption'] ?? ''), 55);
            $quote = $cap !== '' ? ': "' . $cap . '"' : '.';
            $timeRaw = $row['post_created_at'] ?? null;

            $items[] = [
                'key' => $key,
                'type' => 'like',
                'category' => 'activity',
                'actor_name' => (string) ($row['actor_name'] ?: $actor),
                'actor_handle' => $actor,
                'actor_avatar' => resolve_media_url($row['actor_photo'] ?? null),
                'action_text' => 'menyukai postingan ' . $owner . $quote,
                'icon' => 'bi-heart-fill',
                'icon_bg' => '#FCE9EA',
                'icon_color' => '#C94A56',
                'title' => $actor . ' menyukai postingan ' . $owner,
                'message' => $cap !== '' ? '"' . $cap . '"' : 'Menyukai postingan',
                'post_image' => resolve_media_url($row['post_image'] ?? null),
                'link' => 'posts.php',
                'created_at' => $timeRaw,
                'relative_time' => format_relative_time($timeRaw),
                'timestamp' => !empty($timeRaw) ? (int) strtotime((string) $timeRaw) : 0,
                'sort_weight' => 100000 + (int) $row['id'],
                'is_unread' => !isset($seenMap[$key]),
                'is_urgent' => false,
            ];
        }
        mysqli_free_result($resLikes);
    }

    // 2. Notifikasi Komentar pada Postingan
    $resComments = @mysqli_query(
        $conn,
        "SELECT c.id, c.post_id, c.user_uid, c.comment_text, c.created_at,
                u.name AS actor_name, u.username AS actor_username, u.photo_url AS actor_photo,
                p.image_url AS post_image,
                COALESCE(ou.username, ou.name, p.user_uid) AS owner_label
         FROM comments c
         LEFT JOIN users u ON c.user_uid = u.uid
         LEFT JOIN posts p ON c.post_id = p.id
         LEFT JOIN users ou ON p.user_uid = ou.uid
         ORDER BY c.created_at DESC, c.id DESC
         LIMIT 15"
    );
    if ($resComments) {
        while ($row = mysqli_fetch_assoc($resComments)) {
            $key = 'comment_' . $row['id'];
            $actor = notif_actor_label($row['actor_username'] ?? null, $row['actor_name'] ?? null, $row['user_uid'] ?? null);
            $owner = ltrim((string) ($row['owner_label'] ?? 'pengguna'), '@');
            $txt = notif_truncate((string) ($row['comment_text'] ?? ''), 65);
            $timeRaw = $row['created_at'] ?? null;

            $items[] = [
                'key' => $key,
                'type' => 'comment',
                'category' => 'activity',
                'actor_name' => (string) ($row['actor_name'] ?: $actor),
                'actor_handle' => $actor,
                'actor_avatar' => resolve_media_url($row['actor_photo'] ?? null),
                'action_text' => 'mengomentari postingan ' . $owner . ': "' . $txt . '"',
                'icon' => 'bi-chat-dots-fill',
                'icon_bg' => '#E3F2EF',
                'icon_color' => '#2C7769',
                'title' => $actor . ' berkomentar pada ' . $owner,
                'message' => '"' . $txt . '"',
                'post_image' => resolve_media_url($row['post_image'] ?? null),
                'link' => 'posts.php',
                'created_at' => $timeRaw,
                'relative_time' => format_relative_time($timeRaw),
                'timestamp' => !empty($timeRaw) ? (int) strtotime((string) $timeRaw) : 0,
                'sort_weight' => (int) ($row['id'] ?? 0),
                'is_unread' => !isset($seenMap[$key]),
                'is_urgent' => false,
            ];
        }
        mysqli_free_result($resComments);
    }

    // 3. Notifikasi Laporan Masalah
    $resReports = @mysqli_query(
        $conn,
        "SELECT r.id, r.user_uid, r.category, r.description, r.status, r.created_at,
                u.name AS actor_name, u.username AS actor_username, u.photo_url AS actor_photo
         FROM reports r
         LEFT JOIN users u ON r.user_uid = u.uid
         ORDER BY r.created_at DESC, r.id DESC
         LIMIT 15"
    );
    if ($resReports) {
        while ($row = mysqli_fetch_assoc($resReports)) {
            $status = (string) ($row['status'] ?? 'Pending');
            $key = 'report_' . $row['id'] . '_' . $status;
            $actor = notif_actor_label($row['actor_username'] ?? null, $row['actor_name'] ?? null, $row['user_uid'] ?? null);
            $cat = (string) ($row['category'] ?: 'Umum');
            $desc = notif_truncate((string) ($row['description'] ?? ''), 65);
            $timeRaw = $row['created_at'] ?? null;

            $items[] = [
                'key' => $key,
                'type' => 'report',
                'category' => 'report',
                'actor_name' => (string) ($row['actor_name'] ?: $actor),
                'actor_handle' => $actor,
                'actor_avatar' => resolve_media_url($row['actor_photo'] ?? null),
                'action_text' => 'melaporkan masalah "' . $cat . '" (' . $status . '): "' . $desc . '"',
                'icon' => 'bi-flag-fill',
                'icon_bg' => $status === 'Pending' ? '#FDF3DC' : '#E9F5E2',
                'icon_color' => $status === 'Pending' ? '#B47814' : '#165540',
                'title' => 'Laporan ' . $cat . ' (' . $status . ')',
                'message' => $actor . ' — ' . $desc,
                'post_image' => null,
                'link' => 'reports.php',
                'created_at' => $timeRaw,
                'relative_time' => format_relative_time($timeRaw),
                'timestamp' => !empty($timeRaw) ? (int) strtotime((string) $timeRaw) : 0,
                'sort_weight' => (int) ($row['id'] ?? 0),
                'is_unread' => !isset($seenMap[$key]),
                'is_urgent' => ($status === 'Pending'),
            ];
        }
        mysqli_free_result($resReports);
    }

    // 4. Notifikasi Postingan Baru
    $resPosts = @mysqli_query(
        $conn,
        "SELECT p.id, p.user_uid, p.caption, p.image_url, p.location_name, p.created_at,
                u.name AS actor_name, u.username AS actor_username, u.photo_url AS actor_photo
         FROM posts p
         LEFT JOIN users u ON p.user_uid = u.uid
         ORDER BY p.created_at DESC, p.id DESC
         LIMIT 15"
    );
    if ($resPosts) {
        while ($row = mysqli_fetch_assoc($resPosts)) {
            $key = 'post_' . $row['id'];
            $actor = notif_actor_label($row['actor_username'] ?? null, $row['actor_name'] ?? null, $row['user_uid'] ?? null);
            $cap = notif_truncate((string) ($row['caption'] ?? ''), 60);
            $loc = trim((string) ($row['location_name'] ?? ''));
            $actionText = $cap !== ''
                ? 'mengunggah postingan baru: "' . $cap . '"'
                : ($loc !== '' ? 'mengunggah postingan baru di ' . $loc . '.' : 'mengunggah postingan baru.');
            $timeRaw = $row['created_at'] ?? null;

            $items[] = [
                'key' => $key,
                'type' => 'post',
                'category' => 'activity',
                'actor_name' => (string) ($row['actor_name'] ?: $actor),
                'actor_handle' => $actor,
                'actor_avatar' => resolve_media_url($row['actor_photo'] ?? null),
                'action_text' => $actionText,
                'icon' => 'bi-image-fill',
                'icon_bg' => '#E3F2EF',
                'icon_color' => '#2C7769',
                'title' => $actor . ' membuat postingan baru',
                'message' => $cap !== '' ? '"' . $cap . '"' : $actionText,
                'post_image' => resolve_media_url($row['image_url'] ?? null),
                'link' => 'posts.php',
                'created_at' => $timeRaw,
                'relative_time' => format_relative_time($timeRaw),
                'timestamp' => !empty($timeRaw) ? (int) strtotime((string) $timeRaw) : 0,
                'sort_weight' => (int) ($row['id'] ?? 0),
                'is_unread' => !isset($seenMap[$key]),
                'is_urgent' => false,
            ];
        }
        mysqli_free_result($resPosts);
    }

    // 5. Notifikasi Pengguna Baru Terdaftar
    $resUsers = @mysqli_query(
        $conn,
        'SELECT uid, name, username, photo_url, created_at FROM users ORDER BY created_at DESC LIMIT 15'
    );
    if ($resUsers) {
        while ($row = mysqli_fetch_assoc($resUsers)) {
            $key = 'user_' . ($row['uid'] ?? '');
            $actor = notif_actor_label($row['username'] ?? null, $row['name'] ?? null, $row['uid'] ?? null);
            $timeRaw = $row['created_at'] ?? null;

            $items[] = [
                'key' => $key,
                'type' => 'user',
                'category' => 'activity',
                'actor_name' => (string) ($row['name'] ?: $actor),
                'actor_handle' => $actor,
                'actor_avatar' => resolve_media_url($row['photo_url'] ?? null),
                'action_text' => 'mendaftar akun baru di Qcumber.',
                'icon' => 'bi-person-plus-fill',
                'icon_bg' => '#E9F5E2',
                'icon_color' => '#165540',
                'title' => 'Pengguna Baru: ' . ($row['name'] ?? $actor),
                'message' => '@' . $actor . ' mendaftar di Qcumber',
                'post_image' => null,
                'link' => 'users.php',
                'created_at' => $timeRaw,
                'relative_time' => format_relative_time($timeRaw),
                'timestamp' => !empty($timeRaw) ? (int) strtotime((string) $timeRaw) : 0,
                'sort_weight' => 0,
                'is_unread' => !isset($seenMap[$key]),
                'is_urgent' => false,
            ];
        }
        mysqli_free_result($resUsers);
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

    return $items;
}

/**
 * Menandai seluruh notifikasi saat ini sebagai sudah dibaca.
 */
function mark_all_notifications_read(?mysqli $conn): void
{
    $items = fetch_admin_notifications($conn, 60);
    $seen = $_SESSION['notif_seen_keys'] ?? [];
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
    $_SESSION['notif_seen_keys'] = $seen;
}

/**
 * Menandai satu key notifikasi sebagai sudah dibaca.
 */
function mark_single_notification_read(string $key): void
{
    if ($key === '') {
        return;
    }
    $seen = $_SESSION['notif_seen_keys'] ?? [];
    if (!is_array($seen)) {
        $seen = [];
    }
    if (!in_array($key, $seen, true)) {
        $seen[] = $key;
        if (count($seen) > 300) {
            $seen = array_slice($seen, -300);
        }
        $_SESSION['notif_seen_keys'] = $seen;
    }
}
