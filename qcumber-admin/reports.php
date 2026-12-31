<?php
require_once __DIR__ . '/config/koneksi.php';
require_admin_login();

$pageTitle = 'Data Laporan Masalah';
$activePage = 'reports';

$allowedStatuses = ['Pending', 'Diproses', 'Selesai'];

// Proses ubah status laporan via POST + prepared statement
if ($_SERVER['REQUEST_METHOD'] === 'POST' && ($_POST['action'] ?? '') === 'update_status') {
    $csrfToken = $_POST['csrf_token'] ?? null;
    $reportId = filter_input(INPUT_POST, 'report_id', FILTER_VALIDATE_INT);
    $newStatus = trim((string) ($_POST['status'] ?? ''));

    if (!$conn) {
        $_SESSION['flash_error'] = 'Database tidak terhubung.';
    } elseif (!verify_csrf_token($csrfToken)) {
        $_SESSION['flash_error'] = 'Token keamanan tidak valid.';
    } elseif (!$reportId || $reportId <= 0 || !in_array($newStatus, $allowedStatuses, true)) {
        $_SESSION['flash_error'] = 'Data pembaruan status tidak valid.';
    } else {
        $stmt = @mysqli_prepare($conn, 'UPDATE reports SET status = ? WHERE id = ?');
        if ($stmt) {
            mysqli_stmt_bind_param($stmt, 'si', $newStatus, $reportId);
            if (mysqli_stmt_execute($stmt)) {
                $_SESSION['flash_success'] = 'Status laporan #' . $reportId . ' diubah menjadi "' . $newStatus . '".';
            } else {
                $_SESSION['flash_error'] = 'Gagal memperbarui status laporan: ' . mysqli_stmt_error($stmt);
            }
            mysqli_stmt_close($stmt);
        } else {
            $_SESSION['flash_error'] = 'Gagal menyiapkan query pembaruan status.';
        }
    }

    $redirectFilter = isset($_POST['current_filter']) && in_array($_POST['current_filter'], $allowedStatuses, true)
        ? '?status=' . urlencode($_POST['current_filter'])
        : '';
    header('Location: reports.php' . $redirectFilter);
    exit;
}

$flashSuccess = $_SESSION['flash_success'] ?? null;
$flashError = $_SESSION['flash_error'] ?? null;
unset($_SESSION['flash_success'], $_SESSION['flash_error']);

$statusFilter = trim((string) ($_GET['status'] ?? ''));
if (!in_array($statusFilter, $allowedStatuses, true)) {
    $statusFilter = '';
}

$reports = [];
$queryError = null;

if ($conn) {
    $baseSql = 'SELECT r.id, r.user_uid, u.name AS reporter_name, u.username AS reporter_username,
                       r.category, r.description, r.status, r.created_at
                FROM reports r
                LEFT JOIN users u ON r.user_uid = u.uid';

    if ($statusFilter !== '') {
        $stmt = @mysqli_prepare($conn, $baseSql . ' WHERE r.status = ? ORDER BY r.created_at DESC');
        if ($stmt) {
            mysqli_stmt_bind_param($stmt, 's', $statusFilter);
            mysqli_stmt_execute($stmt);
            $result = mysqli_stmt_get_result($stmt);
            if ($result) {
                while ($row = mysqli_fetch_assoc($result)) {
                    $reports[] = $row;
                }
                mysqli_free_result($result);
            }
            mysqli_stmt_close($stmt);
        } else {
            $queryError = 'Gagal memuat data laporan: ' . mysqli_error($conn);
        }
    } else {
        $result = @mysqli_query($conn, $baseSql . ' ORDER BY r.created_at DESC');
        if ($result) {
            while ($row = mysqli_fetch_assoc($result)) {
                $reports[] = $row;
            }
            mysqli_free_result($result);
        } else {
            $queryError = 'Gagal memuat data laporan: ' . mysqli_error($conn);
        }
    }
}

function report_status_badge_class(string $status): string
{
    switch ($status) {
        case 'Selesai':
            return 'text-bg-success';
        case 'Diproses':
            return 'text-bg-primary';
        case 'Pending':
        default:
            return 'text-bg-warning';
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

<div class="card table-card qc-animate qc-table-animate">
    <div class="card-header bg-transparent py-3 px-4 d-flex flex-wrap justify-content-between align-items-center gap-3" style="border-color: var(--qc-border) !important;">
        <div>
            <h2 class="h6 fw-bold mb-0" style="color: var(--qc-dark);">Daftar Laporan Masalah</h2>
            <small style="color: var(--qc-sage-text);">Total ditampilkan: <strong><?= count($reports) ?></strong> laporan</small>
        </div>

        <div class="btn-group btn-group-sm" role="group" aria-label="Filter status laporan">
            <a href="reports.php" class="btn <?= $statusFilter === '' ? 'btn-qc' : 'btn-outline-secondary' ?>">Semua</a>
            <?php foreach ($allowedStatuses as $st): ?>
                <a
                    href="reports.php?status=<?= urlencode($st) ?>"
                    class="btn <?= $statusFilter === $st ? 'btn-qc' : 'btn-outline-secondary' ?>"
                >
                    <?= e($st) ?>
                </a>
            <?php endforeach; ?>
        </div>
    </div>

    <div class="table-responsive">
        <table class="table table-hover align-middle mb-0">
            <thead>
                <tr>
                    <th class="ps-4">No</th>
                    <th>Kategori</th>
                    <th>Isi Laporan</th>
                    <th>Status</th>
                    <th class="pe-4">Ubah Status</th>
                </tr>
            </thead>
            <tbody>
                <?php if (empty($reports)): ?>
                    <tr>
                        <td colspan="5" class="text-center py-5" style="color: var(--qc-sage-text);">
                            <i class="bi bi-flag fs-3 d-block mb-2"></i>
                            Belum ada laporan masalah yang masuk.
                        </td>
                    </tr>
                <?php else: ?>
                    <?php foreach ($reports as $index => $report): ?>
                        <?php $currentStatus = (string) ($report['status'] ?? 'Pending'); ?>
                        <tr>
                            <td class="ps-4"><?= $index + 1 ?></td>
                            <td>
                                <span class="qc-chip">
                                    <?= e($report['category'] ?: 'Umum') ?>
                                </span>
                            </td>
                            <td style="max-width: 420px;">
                                <div class="fw-medium" style="color: var(--qc-dark);"><?= e($report['description'] ?? '-') ?></div>
                                <small style="color: var(--qc-sage-text);">
                                    <?php if (!empty($report['reporter_name'])): ?>
                                        Pelapor: <?= e($report['reporter_name']) ?>
                                        <?php if (!empty($report['reporter_username'])): ?>
                                            (@<?= e(ltrim((string) $report['reporter_username'], '@')) ?>)
                                        <?php endif; ?>
                                        &bull;
                                    <?php elseif (!empty($report['user_uid'])): ?>
                                        UID: <?= e($report['user_uid']) ?> &bull;
                                    <?php endif; ?>
                                    <?= e(format_datetime($report['created_at'] ?? null)) ?>
                                </small>
                            </td>
                            <td>
                                <span class="badge rounded-pill px-3 py-2 <?= e(report_status_badge_class($currentStatus)) ?>">
                                    <?= e($currentStatus) ?>
                                </span>
                            </td>
                            <td class="pe-4">
                                <form method="POST" action="reports.php" class="d-flex align-items-center gap-2">
                                    <input type="hidden" name="csrf_token" value="<?= e(get_csrf_token()) ?>">
                                    <input type="hidden" name="action" value="update_status">
                                    <input type="hidden" name="report_id" value="<?= (int) $report['id'] ?>">
                                    <input type="hidden" name="current_filter" value="<?= e($statusFilter) ?>">

                                    <select name="status" class="form-select form-select-sm rounded-3" style="width: 130px; border-color: var(--qc-border);">
                                        <?php foreach ($allowedStatuses as $st): ?>
                                            <option value="<?= e($st) ?>" <?= $currentStatus === $st ? 'selected' : '' ?>>
                                                <?= e($st) ?>
                                            </option>
                                        <?php endforeach; ?>
                                    </select>
                                    <button type="submit" class="btn btn-sm btn-qc text-nowrap px-3">
                                        Ubah Status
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

<?php require_once __DIR__ . '/includes/footer.php'; ?>
