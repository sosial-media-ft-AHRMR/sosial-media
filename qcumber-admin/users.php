<?php
require_once __DIR__ . '/config/koneksi.php';
require_admin_login();
require_once __DIR__ . '/includes/firebase_sync.php';

sync_firebase_users_to_mysql($conn);

$pageTitle = 'Data Users';
$activePage = 'users';

$search = trim((string) ($_GET['q'] ?? ''));
$users = [];
$queryError = null;

if ($conn) {
    if ($search !== '') {
        $stmt = @mysqli_prepare(
            $conn,
            'SELECT uid, name, username, email, created_at
             FROM users
             WHERE uid LIKE ? OR name LIKE ? OR username LIKE ? OR email LIKE ?
             ORDER BY created_at DESC'
        );
        if ($stmt) {
            $like = '%' . $search . '%';
            mysqli_stmt_bind_param($stmt, 'ssss', $like, $like, $like, $like);
            mysqli_stmt_execute($stmt);
            $result = mysqli_stmt_get_result($stmt);
            if ($result) {
                while ($row = mysqli_fetch_assoc($result)) {
                    $users[] = $row;
                }
                mysqli_free_result($result);
            }
            mysqli_stmt_close($stmt);
        } else {
            $queryError = 'Gagal memuat data users: ' . mysqli_error($conn);
        }
    } else {
        $result = @mysqli_query(
            $conn,
            'SELECT uid, name, username, email, created_at FROM users ORDER BY created_at DESC'
        );
        if ($result) {
            while ($row = mysqli_fetch_assoc($result)) {
                $users[] = $row;
            }
            mysqli_free_result($result);
        } else {
            $queryError = 'Gagal memuat data users: ' . mysqli_error($conn);
        }
    }
}

require_once __DIR__ . '/includes/header.php';
?>

<?php if ($queryError): ?>
    <div class="alert alert-warning shadow-sm rounded-4 qc-animate" role="alert">
        <i class="bi bi-exclamation-circle me-1"></i><?= e($queryError) ?>
    </div>
<?php endif; ?>

<div class="card table-card qc-animate qc-table-animate">
    <div class="card-header bg-transparent py-3 px-4 d-flex flex-wrap justify-content-between align-items-center gap-3" style="border-color: var(--qc-border) !important;">
        <div>
            <h2 class="h6 fw-bold mb-0" style="color: var(--qc-dark);">Daftar Pengguna Terdaftar</h2>
            <small style="color: var(--qc-sage-text);">Total ditampilkan: <strong><?= count($users) ?></strong> pengguna</small>
        </div>

        <form method="GET" action="users.php" class="d-flex gap-2">
            <input
                type="text"
                name="q"
                value="<?= e($search) ?>"
                class="form-control form-control-sm rounded-3"
                placeholder="Cari UID, nama, username, email..."
                style="min-width: 240px; border-color: var(--qc-border);"
            >
            <button type="submit" class="btn btn-sm btn-qc px-3">
                <i class="bi bi-search"></i>
            </button>
            <?php if ($search !== ''): ?>
                <a href="users.php" class="btn btn-sm btn-outline-secondary rounded-3">Reset</a>
            <?php endif; ?>
        </form>
    </div>

    <div class="table-responsive">
        <table class="table table-hover align-middle mb-0">
            <thead>
                <tr>
                    <th class="ps-4">No</th>
                    <th>UID</th>
                    <th>Nama</th>
                    <th>Username</th>
                    <th>Email</th>
                    <th class="pe-4">Tanggal Daftar</th>
                </tr>
            </thead>
            <tbody>
                <?php if (empty($users)): ?>
                    <tr>
                        <td colspan="6" class="text-center py-5" style="color: var(--qc-sage-text);">
                            <i class="bi bi-inbox fs-3 d-block mb-2"></i>
                            Belum ada data pengguna yang sesuai.
                        </td>
                    </tr>
                <?php else: ?>
                    <?php foreach ($users as $index => $user): ?>
                        <tr>
                            <td class="ps-4"><?= $index + 1 ?></td>
                            <td><span class="qc-chip"><code><?= e($user['uid'] ?? '') ?></code></span></td>
                            <td class="fw-semibold" style="color: var(--qc-dark);"><?= e($user['name'] ?? '-') ?></td>
                            <td><span class="fw-medium" style="color: var(--qc-teal);">@<?= e(ltrim((string) ($user['username'] ?? ''), '@')) ?></span></td>
                            <td><?= e($user['email'] ?? '-') ?></td>
                            <td class="pe-4 text-nowrap" style="color: var(--qc-sage-text);"><?= e(format_datetime($user['created_at'] ?? null)) ?></td>
                        </tr>
                    <?php endforeach; ?>
                <?php endif; ?>
            </tbody>
        </table>
    </div>
</div>

<?php require_once __DIR__ . '/includes/footer.php'; ?>
