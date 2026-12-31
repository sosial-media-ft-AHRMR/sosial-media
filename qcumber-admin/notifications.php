<?php
require_once __DIR__ . '/config/koneksi.php';
require_admin_login();
require_once __DIR__ . '/includes/firebase_sync.php';
require_once __DIR__ . '/includes/notifications_helper.php';

sync_firebase_users_to_mysql($conn);

$allowedBackPages = ['index.php', 'users.php', 'posts.php', 'reports.php', 'notifications.php'];

// Tandai sudah dibaca & arahkan saat notifikasi diklik dari dropdown atau daftar
if ($_SERVER['REQUEST_METHOD'] === 'GET' && isset($_GET['open_key'])) {
    $openKey = trim((string) $_GET['open_key']);
    $go = basename((string) ($_GET['go'] ?? 'notifications.php'));
    if (!in_array($go, $allowedBackPages, true)) {
        $go = 'notifications.php';
    }
    if ($openKey !== '') {
        mark_single_notification_read($openKey);
    }
    header('Location: ' . $go);
    exit;
}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $csrfToken = $_POST['csrf_token'] ?? null;
    $action = (string) ($_POST['action'] ?? '');
    $redirectTo = basename((string) ($_POST['redirect_to'] ?? 'notifications.php'));
    if (!in_array($redirectTo, $allowedBackPages, true)) {
        $redirectTo = 'notifications.php';
    }

    if (verify_csrf_token($csrfToken)) {
        if ($action === 'mark_all_read') {
            mark_all_notifications_read($conn);
            $_SESSION['flash_notif_success'] = 'Semua notifikasi telah ditandai sudah dibaca.';
        } elseif ($action === 'mark_one_read') {
            $notifKey = trim((string) ($_POST['notif_key'] ?? ''));
            mark_single_notification_read($notifKey);
        }
    }

    $keepFilter = isset($_POST['current_filter']) ? trim((string) $_POST['current_filter']) : '';
    $suffix = ($redirectTo === 'notifications.php' && $keepFilter !== '' && $keepFilter !== 'all')
        ? '?filter=' . urlencode($keepFilter)
        : '';
    header('Location: ' . $redirectTo . $suffix);
    exit;
}

$pageTitle = 'Notifikasi';
$activePage = 'notifications';

$flashSuccess = $_SESSION['flash_notif_success'] ?? null;
unset($_SESSION['flash_notif_success']);

$filter = (string) ($_GET['filter'] ?? 'all');
$allowedFilters = ['all', 'unread', 'read', 'report', 'activity'];
if (!in_array($filter, $allowedFilters, true)) {
    $filter = 'all';
}

$allNotifications = fetch_admin_notifications($conn, 60);
$unreadItemsAll = [];
$readItemsAll = [];
foreach ($allNotifications as $item) {
    if (!empty($item['is_unread'])) {
        $unreadItemsAll[] = $item;
    } else {
        $readItemsAll[] = $item;
    }
}
$unreadTotal = count($unreadItemsAll);
$readTotal = count($readItemsAll);

$filtered = array_values(array_filter($allNotifications, static function (array $item) use ($filter): bool {
    if ($filter === 'unread') {
        return !empty($item['is_unread']);
    }
    if ($filter === 'read') {
        return empty($item['is_unread']);
    }
    if ($filter === 'report') {
        return ($item['category'] ?? '') === 'report';
    }
    if ($filter === 'activity') {
        return ($item['category'] ?? '') === 'activity';
    }
    return true;
}));

$unreadVisible = [];
$readVisible = [];
foreach ($filtered as $item) {
    if (!empty($item['is_unread'])) {
        $unreadVisible[] = $item;
    } else {
        $readVisible[] = $item;
    }
}

/**
 * Merender satu baris item notifikasi dengan avatar, aksi teks, thumbnail postingan, dan tombol baca.
 */
function render_notification_row(array $notif, int $idx, string $currentFilter): void
{
    $isUnread = !empty($notif['is_unread']);
    $actorInitial = mb_strtoupper(mb_substr((string) ($notif['actor_handle'] ?? 'Q'), 0, 1));
    $openUrl = 'notifications.php?open_key=' . urlencode((string) $notif['key'])
        . '&go=' . urlencode((string) $notif['link']);
    ?>
    <div
        class="list-group-item px-4 py-3 d-flex align-items-center justify-content-between gap-3 qc-notif-row <?= $isUnread ? 'qc-notif-unread' : 'bg-white' ?>"
        style="border-color: rgba(174, 208, 155, 0.35); animation-delay: <?= min($idx * 0.04, 0.32) ?>s;"
    >
        <div class="d-flex align-items-center gap-3 flex-grow-1 min-w-0">
            <!-- Titik Indikator Belum Dibaca -->
            <span
                class="rounded-circle flex-shrink-0"
                style="width: 9px; height: 9px; background-color: <?= $isUnread ? '#165540' : 'transparent' ?>;"
                title="<?= $isUnread ? 'Belum dibaca' : 'Sudah dibaca' ?>"
            ></span>

            <!-- Avatar Akun -->
            <div class="position-relative flex-shrink-0">
                <div
                    class="rounded-circle d-flex align-items-center justify-content-center fw-bold"
                    style="width: 48px; height: 48px; background: linear-gradient(135deg, #165540 0%, #82A86C 100%); color: #FFFFFF; overflow: hidden; border: 2px solid rgba(174, 208, 155, 0.7);"
                >
                    <?php if (!empty($notif['actor_avatar'])): ?>
                        <img
                            src="<?= e($notif['actor_avatar']) ?>"
                            alt="<?= e($notif['actor_name']) ?>"
                            style="width: 100%; height: 100%; object-fit: cover;"
                            onerror="this.style.display='none'; this.nextElementSibling.style.display='inline';"
                        >
                        <span style="display: none;"><?= e($actorInitial) ?></span>
                    <?php else: ?>
                        <span><?= e($actorInitial) ?></span>
                    <?php endif; ?>
                </div>
                <span
                    class="position-absolute bottom-0 end-0 rounded-circle d-inline-flex align-items-center justify-content-center shadow-sm"
                    style="width: 20px; height: 20px; background-color: <?= e($notif['icon_bg']) ?>; color: <?= e($notif['icon_color']) ?>; border: 2px solid #FFFFFF; font-size: 0.65rem;"
                >
                    <i class="bi <?= e($notif['icon']) ?>"></i>
                </span>
            </div>

            <!-- Konten Teks Notifikasi (Klik untuk membuka & tandai sudah dibaca) -->
            <a href="<?= e($openUrl) ?>" class="text-decoration-none flex-grow-1 min-w-0">
                <div style="font-size: 0.93rem; color: #1A2B22; line-height: 1.45;">
                    <strong style="color: var(--qc-dark);"><?= e($notif['actor_handle']) ?></strong>
                    <?= e($notif['action_text']) ?>
                    <?php if (!empty($notif['is_urgent'])): ?>
                        <span class="badge rounded-pill text-bg-warning ms-1" style="font-size: 0.68rem;">Pending</span>
                    <?php endif; ?>
                </div>
                <div class="d-flex align-items-center gap-2 mt-1" style="font-size: 0.78rem; color: var(--qc-sage-text);">
                    <span><?= e($notif['relative_time'] ?? '') ?></span>
                    <span>&bull;</span>
                    <span><?= e(format_datetime($notif['created_at'] ?? null)) ?></span>
                </div>
            </a>
        </div>

        <!-- Thumbnail Postingan & Tombol Aksi -->
        <div class="d-flex align-items-center gap-2 flex-shrink-0">
            <?php if (!empty($notif['post_image'])): ?>
                <a href="<?= e($openUrl) ?>" title="Buka postingan terkait">
                    <img
                        src="<?= e($notif['post_image']) ?>"
                        alt="Pratinjau postingan"
                        class="rounded-3"
                        style="width: 52px; height: 52px; object-fit: cover; border: 1px solid var(--qc-border);"
                    >
                </a>
            <?php endif; ?>

            <?php if ($isUnread): ?>
                <form method="POST" action="notifications.php" class="d-inline">
                    <input type="hidden" name="csrf_token" value="<?= e(get_csrf_token()) ?>">
                    <input type="hidden" name="action" value="mark_one_read">
                    <input type="hidden" name="notif_key" value="<?= e($notif['key']) ?>">
                    <input type="hidden" name="current_filter" value="<?= e($currentFilter) ?>">
                    <input type="hidden" name="redirect_to" value="notifications.php">
                    <button type="submit" class="btn btn-sm btn-outline-success rounded-3 text-nowrap" title="Tandai sudah dibaca">
                        <i class="bi bi-check2 me-1"></i>Dibaca
                    </button>
                </form>
            <?php else: ?>
                <a href="<?= e($notif['link']) ?>" class="btn btn-sm btn-light border rounded-3 text-nowrap" style="color: var(--qc-sage-text);">
                    Buka
                </a>
            <?php endif; ?>
        </div>
    </div>
    <?php
}

require_once __DIR__ . '/includes/header.php';
?>

<?php if ($flashSuccess): ?>
    <div class="alert alert-success alert-dismissible fade show shadow-sm rounded-4 qc-animate" role="alert">
        <i class="bi bi-check-circle me-1"></i><?= e($flashSuccess) ?>
        <button type="button" class="btn-close" data-bs-dismiss="alert" aria-label="Close"></button>
    </div>
<?php endif; ?>

<style>
    .qc-tab-pill {
        border-radius: 999px !important;
        padding: 0.42rem 0.95rem;
        font-size: 0.84rem;
        font-weight: 500;
        border: 1px solid var(--qc-border);
        background-color: #FFFFFF;
        color: var(--qc-sage-text);
        position: relative;
        transition: all 0.2s ease;
    }
    .qc-tab-pill:hover {
        background-color: var(--qc-soft-surface);
        color: var(--qc-dark);
    }
    .qc-tab-pill.active {
        background: linear-gradient(135deg, var(--qc-tint) 0%, #D9EECA 100%);
        color: var(--qc-dark);
        border-color: var(--qc-cucumber);
        font-weight: 600;
    }
    .qc-tab-dot {
        width: 8px;
        height: 8px;
        border-radius: 50%;
        background-color: #165540;
        position: absolute;
        top: -2px;
        right: 2px;
        border: 2px solid #FFFFFF;
    }
    .qc-notif-section-header {
        background-color: #F7FBF4;
        color: var(--qc-sage-text);
        font-size: 0.74rem;
        font-weight: 700;
        letter-spacing: 0.05em;
        border-bottom: 1px solid rgba(174, 208, 155, 0.35);
    }
</style>

<div class="card table-card qc-animate">
    <!-- Bar Tab Notifikasi -->
    <div class="card-header bg-white py-3 px-4 d-flex flex-wrap justify-content-between align-items-center gap-3" style="border-color: var(--qc-border) !important;">
        <div class="d-flex flex-wrap align-items-center gap-2">
            <a href="notifications.php?filter=all" class="btn qc-tab-pill <?= $filter === 'all' ? 'active' : '' ?>">
                Semua (<?= $unreadTotal ?> Baru)
                <?php if ($unreadTotal > 0): ?>
                    <span class="qc-tab-dot"></span>
                <?php endif; ?>
            </a>
            <a href="notifications.php?filter=unread" class="btn qc-tab-pill <?= $filter === 'unread' ? 'active' : '' ?>">
                Belum Dibaca (<?= $unreadTotal ?>)
            </a>
            <a href="notifications.php?filter=read" class="btn qc-tab-pill <?= $filter === 'read' ? 'active' : '' ?>">
                Sudah Dibaca (<?= $readTotal ?>)
            </a>
            <a href="notifications.php?filter=report" class="btn qc-tab-pill <?= $filter === 'report' ? 'active' : '' ?>">
                Laporan
            </a>
        </div>

        <?php if ($unreadTotal > 0): ?>
            <form method="POST" action="notifications.php" class="d-inline">
                <input type="hidden" name="csrf_token" value="<?= e(get_csrf_token()) ?>">
                <input type="hidden" name="action" value="mark_all_read">
                <input type="hidden" name="current_filter" value="<?= e($filter) ?>">
                <input type="hidden" name="redirect_to" value="notifications.php">
                <button type="submit" class="btn btn-sm btn-qc px-3 rounded-pill">
                    <i class="bi bi-check2-all me-1"></i>Tandai Semua Dibaca
                </button>
            </form>
        <?php endif; ?>
    </div>

    <!-- Daftar Notifikasi Dikelompokkan Belum Dibaca & Sudah Dibaca -->
    <?php if (empty($filtered)): ?>
        <div class="text-center py-5" style="color: var(--qc-sage-text);">
            <i class="bi bi-bell-slash fs-2 d-block mb-2"></i>
            Tidak ada notifikasi pada tab ini.
        </div>
    <?php else: ?>
        <?php if (!empty($unreadVisible)): ?>
            <div class="px-4 py-2 qc-notif-section-header">
                BELUM DIBACA &bull; BARU (<?= count($unreadVisible) ?>)
            </div>
            <div class="list-group list-group-flush">
                <?php foreach ($unreadVisible as $idx => $notif): ?>
                    <?php render_notification_row($notif, $idx, $filter); ?>
                <?php endforeach; ?>
            </div>
        <?php endif; ?>

        <?php if (!empty($readVisible)): ?>
            <div class="px-4 py-2 qc-notif-section-header <?= !empty($unreadVisible) ? 'border-top' : '' ?>" style="border-color: rgba(174, 208, 155, 0.35) !important;">
                SUDAH DIBACA &bull; SEBELUMNYA (<?= count($readVisible) ?>)
            </div>
            <div class="list-group list-group-flush">
                <?php foreach ($readVisible as $idx => $notif): ?>
                    <?php render_notification_row($notif, $idx, $filter); ?>
                <?php endforeach; ?>
            </div>
        <?php endif; ?>
    <?php endif; ?>
</div>

<?php require_once __DIR__ . '/includes/footer.php'; ?>
