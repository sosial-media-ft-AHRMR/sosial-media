<?php
/**
 * GET /stories_get.php
 * Mengambil seluruh story ("Slice") aktif yang belum kedaluwarsa,
 * dikelompokkan per akun agar sesuai dengan StoryItem multi-slide di Flutter.
 */
require_once __DIR__ . '/config/koneksi.php';
require_once __DIR__ . '/config/helpers.php';

require_method(['GET']);

$includeExpired = isset($_GET['include_expired']) && $_GET['include_expired'] === '1';
if (!$includeExpired) {
    purge_expired_stories($conn);
}

$sql = 'SELECT
          s.id,
          s.user_uid,
          u.name AS user_name,
          u.username,
          u.photo_url AS user_photo_url,
          s.image_url,
          s.caption,
          s.created_at,
          s.expires_at
        FROM stories s
        INNER JOIN users u ON u.uid = s.user_uid';

if (!$includeExpired) {
    $sql .= ' WHERE (s.expires_at IS NOT NULL AND s.expires_at > NOW())'
        . ' OR (s.expires_at IS NULL AND s.created_at > DATE_SUB(NOW(), INTERVAL 24 HOUR))';
}

$sql .= ' ORDER BY s.created_at DESC, s.id ASC LIMIT 200';

$res = mysqli_query($conn, $sql);
if (!$res) {
    server_error('stories_get query', mysqli_error($conn), 'Gagal mengambil data stories.');
}

$grouped = [];
while ($row = mysqli_fetch_assoc($res)) {
    $uid = $row['user_uid'];
    $imgUrl = resolve_media_url($row['image_url']);

    if (!isset($grouped[$uid])) {
        $grouped[$uid] = [
            'user_uid' => $uid,
            'user_name' => $row['user_name'],
            'username' => $row['username'],
            'user_photo_url' => resolve_media_url($row['user_photo_url']),
            'cover_image_url' => $imgUrl,
            'slides' => [],
        ];
    }

    $grouped[$uid]['slides'][] = [
        'id' => (int)$row['id'],
        'image_url' => $imgUrl,
        'caption' => $row['caption'],
        'created_at' => $row['created_at'],
        'expires_at' => $row['expires_at'],
    ];
}
mysqli_free_result($res);

respond(true, 'Daftar stories berhasil diambil.', array_values($grouped));
