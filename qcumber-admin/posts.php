<?php
require_once __DIR__ . '/config/koneksi.php';
require_admin_login();

$pageTitle = 'Data Postingan';
$activePage = 'posts';

/**
 * Mengubah nilai image_url dari database menjadi URL gambar yang dapat dimuat browser admin.
 */
function resolve_post_image_url(?string $rawUrl): ?string
{
    return resolve_media_url($rawUrl);
}

// Proses hapus postingan via POST + prepared statement
if ($_SERVER['REQUEST_METHOD'] === 'POST' && ($_POST['action'] ?? '') === 'delete') {
    $csrfToken = $_POST['csrf_token'] ?? null;
    $postId = filter_input(INPUT_POST, 'post_id', FILTER_VALIDATE_INT);

    if (!$conn) {
        $_SESSION['flash_error'] = 'Database tidak terhubung.';
    } elseif (!verify_csrf_token($csrfToken)) {
        $_SESSION['flash_error'] = 'Token keamanan tidak valid.';
    } elseif (!$postId || $postId <= 0) {
        $_SESSION['flash_error'] = 'ID postingan tidak valid.';
    } else {
        $deletedImageUrl = null;
        $stmtGetImg = @mysqli_prepare($conn, 'SELECT image_url FROM posts WHERE id = ? LIMIT 1');
        if ($stmtGetImg) {
            mysqli_stmt_bind_param($stmtGetImg, 'i', $postId);
            mysqli_stmt_execute($stmtGetImg);
            $imgRow = mysqli_fetch_assoc(mysqli_stmt_get_result($stmtGetImg));
            $deletedImageUrl = $imgRow['image_url'] ?? null;
            mysqli_stmt_close($stmtGetImg);
        }

        mysqli_begin_transaction($conn);
        $ok = true;

        $stmtLikes = @mysqli_prepare($conn, 'DELETE FROM likes WHERE post_id = ?');
        if ($stmtLikes) {
            mysqli_stmt_bind_param($stmtLikes, 'i', $postId);
            $ok = $ok && mysqli_stmt_execute($stmtLikes);
            mysqli_stmt_close($stmtLikes);
        } else {
            $ok = false;
        }

        $stmtComments = @mysqli_prepare($conn, 'DELETE FROM comments WHERE post_id = ?');
        if ($stmtComments) {
            mysqli_stmt_bind_param($stmtComments, 'i', $postId);
            $ok = $ok && mysqli_stmt_execute($stmtComments);
            mysqli_stmt_close($stmtComments);
        } else {
            $ok = false;
        }

        $stmtPost = @mysqli_prepare($conn, 'DELETE FROM posts WHERE id = ?');
        if ($stmtPost) {
            mysqli_stmt_bind_param($stmtPost, 'i', $postId);
            $ok = $ok && mysqli_stmt_execute($stmtPost);
            $affected = mysqli_stmt_affected_rows($stmtPost);
            mysqli_stmt_close($stmtPost);
        } else {
            $ok = false;
            $affected = 0;
        }

        if ($ok && $affected > 0) {
            mysqli_commit($conn);
            if (is_string($deletedImageUrl) && str_starts_with($deletedImageUrl, 'uploads/') && !str_contains($deletedImageUrl, '..')) {
                $uploadsRoot = realpath(dirname(__DIR__) . DIRECTORY_SEPARATOR . 'qcumber-api' . DIRECTORY_SEPARATOR . 'uploads');
                $candidate = realpath(dirname(__DIR__) . DIRECTORY_SEPARATOR . 'qcumber-api' . DIRECTORY_SEPARATOR . str_replace('/', DIRECTORY_SEPARATOR, $deletedImageUrl));
                if ($uploadsRoot !== false && $candidate !== false) {
                    $prefix = rtrim($uploadsRoot, DIRECTORY_SEPARATOR) . DIRECTORY_SEPARATOR;
                    if (str_starts_with($candidate, $prefix) && is_file($candidate)) {
                        @unlink($candidate);
                    }
                }
            }
            $_SESSION['flash_success'] = 'Postingan #' . $postId . ' berhasil dihapus.';
        } else {
            mysqli_rollback($conn);
            $_SESSION['flash_error'] = 'Postingan gagal dihapus atau tidak ditemukan.';
        }
    }

    header('Location: posts.php');
    exit;
}

$flashSuccess = $_SESSION['flash_success'] ?? null;
$flashError = $_SESSION['flash_error'] ?? null;
unset($_SESSION['flash_success'], $_SESSION['flash_error']);

$search = trim((string) ($_GET['q'] ?? ''));
$posts = [];
$queryError = null;

if ($conn) {
    $baseSql = 'SELECT p.id, p.user_uid, COALESCE(u.name, p.user_uid) AS author_name,
                       u.username AS author_username, p.caption, p.image_url,
                       p.location_name, p.created_at,
                       (SELECT COUNT(*) FROM likes l WHERE l.post_id = p.id) AS total_likes,
                       (SELECT COUNT(*) FROM comments c WHERE c.post_id = p.id) AS total_comments
                FROM posts p
                LEFT JOIN users u ON p.user_uid = u.uid';

    if ($search !== '') {
        $stmt = @mysqli_prepare(
            $conn,
            $baseSql . ' WHERE p.caption LIKE ? OR p.location_name LIKE ? OR u.name LIKE ? OR u.username LIKE ?
                         ORDER BY p.created_at DESC'
        );
        if ($stmt) {
            $like = '%' . $search . '%';
            mysqli_stmt_bind_param($stmt, 'ssss', $like, $like, $like, $like);
            mysqli_stmt_execute($stmt);
            $result = mysqli_stmt_get_result($stmt);
            if ($result) {
                while ($row = mysqli_fetch_assoc($result)) {
                    $posts[] = $row;
                }
                mysqli_free_result($result);
            }
            mysqli_stmt_close($stmt);
        } else {
            $queryError = 'Gagal memuat data postingan: ' . mysqli_error($conn);
        }
    } else {
        $result = @mysqli_query($conn, $baseSql . ' ORDER BY p.created_at DESC');
        if ($result) {
            while ($row = mysqli_fetch_assoc($result)) {
                $posts[] = $row;
            }
            mysqli_free_result($result);
        } else {
            $queryError = 'Gagal memuat data postingan: ' . mysqli_error($conn);
        }
    }

    // Ambil daftar akun yang menyukai dan berkomentar pada postingan yang ditampilkan
    $likesByPost = [];
    $commentsByPost = [];
    if (!empty($posts)) {
        $postIds = array_values(array_filter(array_map(static function (array $p): int {
            return (int) ($p['id'] ?? 0);
        }, $posts), static function (int $id): bool {
            return $id > 0;
        }));

        if (!empty($postIds)) {
            $idList = implode(',', $postIds);

            $resLikes = @mysqli_query(
                $conn,
                "SELECT l.post_id, COALESCE(u.name, l.user_uid) AS name, u.username, l.user_uid
                 FROM likes l
                 LEFT JOIN users u ON l.user_uid = u.uid
                 WHERE l.post_id IN ($idList)
                 ORDER BY l.id DESC"
            );
            if ($resLikes) {
                while ($row = mysqli_fetch_assoc($resLikes)) {
                    $pid = (int) $row['post_id'];
                    $uname = ltrim((string) ($row['username'] ?? ''), '@');
                    $likesByPost[$pid][] = [
                        'name' => (string) ($row['name'] ?? '-'),
                        'handle' => $uname !== '' ? '@' . $uname : (string) ($row['user_uid'] ?? ''),
                    ];
                }
                mysqli_free_result($resLikes);
            }

            $resComments = @mysqli_query(
                $conn,
                "SELECT c.post_id, COALESCE(u.name, c.user_uid) AS name, u.username, c.user_uid,
                        c.comment_text, c.created_at
                 FROM comments c
                 LEFT JOIN users u ON c.user_uid = u.uid
                 WHERE c.post_id IN ($idList)
                 ORDER BY c.created_at ASC, c.id ASC"
            );
            if ($resComments) {
                while ($row = mysqli_fetch_assoc($resComments)) {
                    $pid = (int) $row['post_id'];
                    $uname = ltrim((string) ($row['username'] ?? ''), '@');
                    $commentsByPost[$pid][] = [
                        'name' => (string) ($row['name'] ?? '-'),
                        'handle' => $uname !== '' ? '@' . $uname : (string) ($row['user_uid'] ?? ''),
                        'comment_text' => (string) ($row['comment_text'] ?? ''),
                        'created_at' => format_datetime($row['created_at'] ?? null),
                    ];
                }
                mysqli_free_result($resComments);
            }
        }
    }
}

require_once __DIR__ . '/includes/header.php';
?>

<?php if ($flashSuccess): ?>
    <div class="alert alert-success alert-dismissible fade show shadow-sm rounded-4 qc-animate" role="alert">
        <i class="bi bi-check-circle me-1"></i><?= e($flashSuccess) ?>
        <button type="button" class="btn-close" data-bs-dismiss="alert" aria-label="Close"></button>
    </div>
<?php endif; ?>

<?php if ($flashError): ?>
    <div class="alert alert-danger alert-dismissible fade show shadow-sm rounded-4 qc-animate" role="alert">
        <i class="bi bi-exclamation-circle me-1"></i><?= e($flashError) ?>
        <button type="button" class="btn-close" data-bs-dismiss="alert" aria-label="Close"></button>
    </div>
<?php endif; ?>

<?php if ($queryError): ?>
    <div class="alert alert-warning shadow-sm rounded-4 qc-animate" role="alert">
        <i class="bi bi-exclamation-circle me-1"></i><?= e($queryError) ?>
    </div>
<?php endif; ?>

<style>
    .qc-post-thumb {
        width: 82px;
        height: 62px;
        border-radius: 12px;
        overflow: hidden;
        border: 1px solid var(--qc-border);
        background-color: var(--qc-soft-surface);
        display: flex;
        align-items: center;
        justify-content: center;
        cursor: pointer;
        position: relative;
        transition: transform 0.22s ease, box-shadow 0.22s ease;
    }
    .qc-post-thumb:hover {
        transform: scale(1.05);
        box-shadow: 0 8px 18px rgba(22, 85, 64, 0.16);
    }
    .qc-post-thumb img {
        width: 100%;
        height: 100%;
        object-fit: cover;
        display: block;
    }
    .qc-post-thumb-empty {
        width: 82px;
        height: 62px;
        border-radius: 12px;
        border: 1px dashed rgba(130, 168, 108, 0.65);
        background-color: var(--qc-soft-surface);
        color: var(--qc-sage-text);
        display: flex;
        flex-direction: column;
        align-items: center;
        justify-content: center;
        font-size: 0.65rem;
        text-align: center;
    }
</style>

<div class="card table-card qc-animate qc-table-animate">
    <div class="card-header bg-transparent py-3 px-4 d-flex flex-wrap justify-content-between align-items-center gap-3" style="border-color: var(--qc-border) !important;">
        <div>
            <h2 class="h6 fw-bold mb-0" style="color: var(--qc-dark);">Daftar Postingan Pengguna</h2>
            <small style="color: var(--qc-sage-text);">Total ditampilkan: <strong><?= count($posts) ?></strong> postingan</small>
        </div>

        <form method="GET" action="posts.php" class="d-flex gap-2">
            <input
                type="text"
                name="q"
                value="<?= e($search) ?>"
                class="form-control form-control-sm rounded-3"
                placeholder="Cari penulis, caption, lokasi..."
                style="min-width: 240px; border-color: var(--qc-border);"
            >
            <button type="submit" class="btn btn-sm btn-qc px-3">
                <i class="bi bi-search"></i>
            </button>
            <?php if ($search !== ''): ?>
                <a href="posts.php" class="btn btn-sm btn-outline-secondary rounded-3">Reset</a>
            <?php endif; ?>
        </form>
    </div>

    <div class="table-responsive">
        <table class="table table-hover align-middle mb-0">
            <thead>
                <tr>
                    <th class="ps-4">No</th>
                    <th>Gambar</th>
                    <th>Penulis</th>
                    <th>Caption</th>
                    <th>Lokasi</th>
                    <th>Waktu</th>
                    <th class="pe-4 text-end">Aksi</th>
                </tr>
            </thead>
            <tbody>
                <?php if (empty($posts)): ?>
                    <tr>
                        <td colspan="7" class="text-center py-5" style="color: var(--qc-sage-text);">
                            <i class="bi bi-images fs-3 d-block mb-2"></i>
                            Belum ada data postingan.
                        </td>
                    </tr>
                <?php else: ?>
                    <?php foreach ($posts as $index => $post): ?>
                        <?php
                        $resolvedImageUrl = resolve_post_image_url($post['image_url'] ?? null);
                        $authorName = (string) ($post['author_name'] ?? '-');
                        $authorHandle = !empty($post['author_username'])
                            ? '@' . ltrim((string) $post['author_username'], '@')
                            : (string) ($post['user_uid'] ?? '');
                        $captionText = ($post['caption'] ?? '') !== '' ? (string) $post['caption'] : '-';
                        $locationText = !empty($post['location_name']) ? (string) $post['location_name'] : '-';
                        $formattedTime = format_datetime($post['created_at'] ?? null);
                        $postIdInt = (int) ($post['id'] ?? 0);
                        $likesCount = (int) ($post['total_likes'] ?? 0);
                        $commentsCount = (int) ($post['total_comments'] ?? 0);
                        $postLikesJson = json_encode(
                            $likesByPost[$postIdInt] ?? [],
                            JSON_HEX_TAG | JSON_HEX_APOS | JSON_HEX_QUOT | JSON_HEX_AMP
                        );
                        $postCommentsJson = json_encode(
                            $commentsByPost[$postIdInt] ?? [],
                            JSON_HEX_TAG | JSON_HEX_APOS | JSON_HEX_QUOT | JSON_HEX_AMP
                        );
                        ?>
                        <tr>
                            <td class="ps-4"><?= $index + 1 ?></td>
                            <td>
                                <?php if ($resolvedImageUrl !== null): ?>
                                    <button
                                        type="button"
                                        class="qc-post-thumb p-0 border-0"
                                        data-bs-toggle="modal"
                                        data-bs-target="#qcPostPreviewModal"
                                        data-author="<?= e($authorName) ?>"
                                        data-handle="<?= e($authorHandle) ?>"
                                        data-caption="<?= e($captionText) ?>"
                                        data-location="<?= e($locationText) ?>"
                                        data-time="<?= e($formattedTime) ?>"
                                        data-likes="<?= $likesCount ?>"
                                        data-comments="<?= $commentsCount ?>"
                                        data-image="<?= e($resolvedImageUrl) ?>"
                                        data-likes-list="<?= e($postLikesJson ?: '[]') ?>"
                                        data-comments-list="<?= e($postCommentsJson ?: '[]') ?>"
                                        title="Klik untuk melihat postingan lengkap"
                                    >
                                        <img
                                            src="<?= e($resolvedImageUrl) ?>"
                                            alt="Gambar postingan oleh <?= e($authorName) ?>"
                                            onerror="this.style.display='none'; this.nextElementSibling.style.display='flex';"
                                        >
                                        <span class="qc-post-thumb-empty border-0 w-100 h-100" style="display: none;">
                                            <i class="bi bi-image-alt fs-6"></i>
                                            <span>Gagal muat</span>
                                        </span>
                                    </button>
                                <?php else: ?>
                                    <div class="qc-post-thumb-empty">
                                        <i class="bi bi-image fs-6 mb-1"></i>
                                        <span>Tanpa foto</span>
                                    </div>
                                <?php endif; ?>
                            </td>
                            <td>
                                <div class="fw-semibold" style="color: var(--qc-dark);"><?= e($authorName) ?></div>
                                <small style="color: var(--qc-teal);"><?= e($authorHandle) ?></small>
                            </td>
                            <td style="max-width: 320px;">
                                <div><?= e($captionText) ?></div>
                                <small style="color: var(--qc-sage-text); font-size: 0.74rem;">
                                    <i class="bi bi-heart-fill text-danger me-1"></i><?= $likesCount ?>
                                    &nbsp;&bull;&nbsp;
                                    <i class="bi bi-chat-fill me-1" style="color: var(--qc-teal);"></i><?= $commentsCount ?>
                                </small>
                            </td>
                            <td>
                                <?php if (!empty($post['location_name'])): ?>
                                    <span class="qc-chip text-nowrap"><i class="bi bi-geo-alt-fill me-1"></i><?= e($post['location_name']) ?></span>
                                <?php else: ?>
                                    <span class="text-muted">-</span>
                                <?php endif; ?>
                            </td>
                            <td class="text-nowrap" style="color: var(--qc-sage-text);"><?= e($formattedTime) ?></td>
                            <td class="pe-4 text-end text-nowrap">
                                <button
                                    type="button"
                                    class="btn btn-sm btn-outline-success rounded-3 me-1"
                                    data-bs-toggle="modal"
                                    data-bs-target="#qcPostPreviewModal"
                                    data-author="<?= e($authorName) ?>"
                                    data-handle="<?= e($authorHandle) ?>"
                                    data-caption="<?= e($captionText) ?>"
                                    data-location="<?= e($locationText) ?>"
                                    data-time="<?= e($formattedTime) ?>"
                                    data-likes="<?= $likesCount ?>"
                                    data-comments="<?= $commentsCount ?>"
                                    data-image="<?= e($resolvedImageUrl ?? '') ?>"
                                    data-likes-list="<?= e($postLikesJson ?: '[]') ?>"
                                    data-comments-list="<?= e($postCommentsJson ?: '[]') ?>"
                                    title="Lihat Postingan Lengkap"
                                >
                                    <i class="bi bi-eye me-1"></i>Lihat
                                </button>
                                <form
                                    method="POST"
                                    action="posts.php"
                                    class="d-inline"
                                    onsubmit="return confirm('Yakin ingin menghapus postingan ini?');"
                                >
                                    <input type="hidden" name="csrf_token" value="<?= e(get_csrf_token()) ?>">
                                    <input type="hidden" name="action" value="delete">
                                    <input type="hidden" name="post_id" value="<?= (int) $post['id'] ?>">
                                    <button type="submit" class="btn btn-sm btn-outline-danger rounded-3 text-nowrap">
                                        <i class="bi bi-trash me-1"></i>Hapus
                                    </button>
                                </form>
                            </td>
                        </tr>
                    <?php endforeach; ?>
                <?php endif; ?>
            </tbody>
        </table>
    </div>
</div>

<!-- Modal Pratinjau Postingan Lengkap -->
<div class="modal fade" id="qcPostPreviewModal" tabindex="-1" aria-labelledby="qcPostPreviewLabel" aria-hidden="true">
    <div class="modal-dialog modal-dialog-centered modal-dialog-scrollable modal-md">
        <div class="modal-content border-0 shadow-lg" style="border-radius: 22px; overflow: hidden;">
            <div class="modal-header border-bottom" style="background-color: var(--qc-soft-surface); border-color: var(--qc-border) !important;">
                <div>
                    <h5 class="modal-title fw-bold mb-0" id="qcPostPreviewLabel" style="color: var(--qc-dark);">Detail Postingan</h5>
                    <small id="qcModalHandle" style="color: var(--qc-teal);"></small>
                </div>
                <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Tutup"></button>
            </div>
            <div class="modal-body p-0 bg-white">
                <div id="qcModalImageWrap" class="bg-light d-flex align-items-center justify-content-center" style="max-height: 420px; overflow: hidden;">
                    <img id="qcModalImage" src="" alt="Pratinjau Postingan" class="w-100" style="max-height: 420px; object-fit: contain; background: #F3F8F1;">
                </div>
                <div id="qcModalNoImage" class="py-5 text-center d-none" style="background-color: var(--qc-soft-surface); color: var(--qc-sage-text);">
                    <i class="bi bi-image fs-1 d-block mb-2"></i>
                    <span class="small">Postingan ini tidak memiliki gambar</span>
                </div>
                <div class="p-4">
                    <div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-2">
                        <span class="qc-chip" id="qcModalLocationWrap">
                            <i class="bi bi-geo-alt-fill me-1"></i><span id="qcModalLocation">-</span>
                        </span>
                        <small id="qcModalTime" style="color: var(--qc-sage-text);"></small>
                    </div>
                    <p id="qcModalCaption" class="mb-3" style="color: #1A2B22; white-space: pre-wrap;"></p>
                    <div class="d-flex gap-3 small pt-2 border-top mb-3" style="border-color: rgba(174, 208, 155, 0.45) !important; color: var(--qc-sage-text);">
                        <span><i class="bi bi-heart-fill text-danger me-1"></i><strong id="qcModalLikes">0</strong> Like</span>
                        <span><i class="bi bi-chat-fill me-1" style="color: var(--qc-teal);"></i><strong id="qcModalComments">0</strong> Komentar</span>
                    </div>

                    <!-- Daftar Akun yang Menyukai -->
                    <div class="mb-3">
                        <div class="small fw-semibold mb-2" style="color: var(--qc-dark);">
                            <i class="bi bi-heart-fill text-danger me-1"></i>Disukai oleh
                        </div>
                        <div id="qcModalLikesList" class="d-flex flex-wrap gap-1"></div>
                    </div>

                    <!-- Daftar Komentar -->
                    <div>
                        <div class="small fw-semibold mb-2" style="color: var(--qc-dark);">
                            <i class="bi bi-chat-dots-fill me-1" style="color: var(--qc-teal);"></i>Komentar
                        </div>
                        <div id="qcModalCommentsList" class="d-flex flex-column gap-2"></div>
                    </div>
                </div>
            </div>
        </div>
    </div>
</div>

<script>
document.addEventListener('DOMContentLoaded', function () {
    const modalEl = document.getElementById('qcPostPreviewModal');
    if (!modalEl) return;

    modalEl.addEventListener('show.bs.modal', function (event) {
        const trigger = event.relatedTarget;
        if (!trigger) return;

        const author = trigger.getAttribute('data-author') || '-';
        const handle = trigger.getAttribute('data-handle') || '';
        const caption = trigger.getAttribute('data-caption') || '-';
        const location = trigger.getAttribute('data-location') || '-';
        const time = trigger.getAttribute('data-time') || '-';
        const likes = trigger.getAttribute('data-likes') || '0';
        const comments = trigger.getAttribute('data-comments') || '0';
        const image = trigger.getAttribute('data-image') || '';

        let likesList = [];
        let commentsList = [];
        try {
            likesList = JSON.parse(trigger.getAttribute('data-likes-list') || '[]');
        } catch (e) {
            likesList = [];
        }
        try {
            commentsList = JSON.parse(trigger.getAttribute('data-comments-list') || '[]');
        } catch (e) {
            commentsList = [];
        }

        document.getElementById('qcPostPreviewLabel').textContent = author;
        document.getElementById('qcModalHandle').textContent = handle;
        document.getElementById('qcModalCaption').textContent = caption;
        document.getElementById('qcModalLocation').textContent = location;
        document.getElementById('qcModalTime').textContent = time;
        document.getElementById('qcModalLikes').textContent = likes;
        document.getElementById('qcModalComments').textContent = comments;

        const locWrap = document.getElementById('qcModalLocationWrap');
        locWrap.style.display = (location && location !== '-') ? 'inline-block' : 'none';

        const imgWrap = document.getElementById('qcModalImageWrap');
        const noImg = document.getElementById('qcModalNoImage');
        const imgEl = document.getElementById('qcModalImage');

        if (image) {
            imgEl.src = image;
            imgWrap.classList.remove('d-none');
            noImg.classList.add('d-none');
        } else {
            imgEl.removeAttribute('src');
            imgWrap.classList.add('d-none');
            noImg.classList.remove('d-none');
        }

        // Render daftar penyuka
        const likesContainer = document.getElementById('qcModalLikesList');
        likesContainer.innerHTML = '';
        if (!Array.isArray(likesList) || likesList.length === 0) {
            const emptyLike = document.createElement('span');
            emptyLike.className = 'small text-muted';
            emptyLike.textContent = 'Belum ada yang menyukai.';
            likesContainer.appendChild(emptyLike);
        } else {
            likesList.forEach(function (item) {
                const pill = document.createElement('span');
                pill.className = 'qc-chip';
                const labelName = item.name || '-';
                const labelHandle = item.handle ? ' (' + item.handle + ')' : '';
                pill.textContent = labelName + labelHandle;
                likesContainer.appendChild(pill);
            });
        }

        // Render daftar komentar
        const commentsContainer = document.getElementById('qcModalCommentsList');
        commentsContainer.innerHTML = '';
        if (!Array.isArray(commentsList) || commentsList.length === 0) {
            const emptyComment = document.createElement('div');
            emptyComment.className = 'small text-muted';
            emptyComment.textContent = 'Belum ada komentar.';
            commentsContainer.appendChild(emptyComment);
        } else {
            commentsList.forEach(function (item) {
                const box = document.createElement('div');
                box.className = 'p-2 rounded-3 border';
                box.style.backgroundColor = '#F7FBF4';
                box.style.borderColor = 'rgba(174, 208, 155, 0.55)';

                const header = document.createElement('div');
                header.className = 'd-flex justify-content-between align-items-center gap-2 mb-1';

                const who = document.createElement('div');
                who.className = 'small fw-semibold';
                who.style.color = '#134D39';
                who.textContent = (item.name || '-') + (item.handle ? ' (' + item.handle + ')' : '');

                const when = document.createElement('small');
                when.className = 'text-muted';
                when.style.fontSize = '0.7rem';
                when.textContent = item.created_at || '';

                const body = document.createElement('div');
                body.className = 'small';
                body.style.color = '#1A2B22';
                body.style.whiteSpace = 'pre-wrap';
                body.textContent = item.comment_text || '';

                header.appendChild(who);
                header.appendChild(when);
                box.appendChild(header);
                box.appendChild(body);
                commentsContainer.appendChild(box);
            });
        }
    });
});
</script>

<?php require_once __DIR__ . '/includes/footer.php'; ?>
