<?php
require_once __DIR__ . '/config/koneksi.php';

// Jika sudah login, langsung arahkan ke dashboard
if (is_admin_logged_in()) {
    header('Location: index.php');
    exit;
}

$error = null;
$usernameValue = '';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $username = trim((string) ($_POST['username'] ?? ''));
    $password = (string) ($_POST['password'] ?? '');
    $csrfToken = $_POST['csrf_token'] ?? null;
    $usernameValue = $username;

    if (!verify_csrf_token($csrfToken)) {
        $error = 'Sesi formulir tidak valid. Silakan muat ulang halaman dan coba lagi.';
    } elseif ($username === '' || $password === '') {
        $error = 'Username dan password wajib diisi.';
    } elseif (verify_admin_credentials($username, $password)) {
        session_regenerate_id(true);
        $_SESSION['admin_logged_in'] = true;
        $_SESSION['admin_username'] = $username;
        $_SESSION['login_time'] = date('Y-m-d H:i:s');
        header('Location: index.php');
        exit;
    } else {
        $error = 'Username atau password salah.';
    }
}

$loggedOut = isset($_GET['logged_out']) && $_GET['logged_out'] === '1';
?>
<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Login Admin - Qcumber Web Admin</title>
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=Poppins:wght@400;500;600;700&display=swap" rel="stylesheet">
    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
    <link href="https://cdn.jsdelivr.net/npm/bootstrap-icons@1.11.3/font/bootstrap-icons.min.css" rel="stylesheet">
    <style>
        * {
            font-family: 'Poppins', system-ui, -apple-system, sans-serif;
        }
        body {
            /* Gradien selaras Splash Screen & Mode Terang Qcumber (Figma) */
            background: linear-gradient(180deg, #82A86C 0%, #AED09B 34%, #E9F5E2 70%, #FFFFFF 100%);
            min-height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
            padding: 1.25rem;
            position: relative;
            overflow: hidden;
        }
        .qc-orb {
            position: absolute;
            border-radius: 50%;
            pointer-events: none;
            filter: blur(2px);
        }
        .qc-orb-1 {
            width: 340px;
            height: 340px;
            background: radial-gradient(circle, rgba(22, 85, 64, 0.22) 0%, rgba(22, 85, 64, 0) 70%);
            top: -90px;
            right: -70px;
            animation: qcDriftA 9s ease-in-out infinite;
        }
        .qc-orb-2 {
            width: 280px;
            height: 280px;
            background: radial-gradient(circle, rgba(199, 227, 159, 0.6) 0%, rgba(199, 227, 159, 0) 70%);
            bottom: -70px;
            left: -60px;
            animation: qcDriftB 11s ease-in-out infinite;
        }
        .login-card {
            max-width: 430px;
            width: 100%;
            background: rgba(255, 255, 255, 0.92);
            backdrop-filter: blur(16px);
            -webkit-backdrop-filter: blur(16px);
            border: 1px solid rgba(174, 208, 155, 0.7);
            border-radius: 26px;
            box-shadow: 0 24px 60px rgba(19, 77, 57, 0.18);
            position: relative;
            z-index: 1;
            animation: qcCardEntrance 0.65s cubic-bezier(0.22, 1, 0.36, 1) both;
        }
        .logo-frame {
            width: 82px;
            height: 82px;
            padding: 3px;
            border-radius: 24px;
            background: linear-gradient(180deg, #165540 0%, #C7E39F 100%);
            display: inline-flex;
            align-items: center;
            justify-content: center;
            box-shadow: 0 10px 24px rgba(22, 85, 64, 0.18);
            animation: qcLogoFloat 4.5s ease-in-out infinite;
        }
        .logo-frame-inner {
            width: 100%;
            height: 100%;
            background: #FFFFFF;
            border-radius: 21px;
            padding: 10px;
            display: flex;
            align-items: center;
            justify-content: center;
        }
        .input-group-text {
            background-color: #F3F8F1;
            border-color: #D5E5CD;
            color: #165540;
        }
        .form-control {
            border-color: #D5E5CD;
        }
        .form-control:focus {
            border-color: #82A86C;
            box-shadow: 0 0 0 0.22rem rgba(130, 168, 108, 0.24);
        }
        .btn-qc {
            background: linear-gradient(135deg, #165540 0%, #2C7769 100%);
            border: none;
            color: #FFFFFF;
            border-radius: 12px;
            transition: transform 0.2s ease, box-shadow 0.2s ease, filter 0.2s ease;
        }
        .btn-qc:hover {
            color: #FFFFFF;
            filter: brightness(1.06);
            transform: translateY(-2px);
            box-shadow: 0 10px 22px rgba(22, 85, 64, 0.28);
        }
        @keyframes qcCardEntrance {
            from {
                opacity: 0;
                transform: translateY(22px) scale(0.98);
            }
            to {
                opacity: 1;
                transform: translateY(0) scale(1);
            }
        }
        @keyframes qcLogoFloat {
            0%, 100% { transform: translateY(0); }
            50% { transform: translateY(-5px); }
        }
        @keyframes qcDriftA {
            0%, 100% { transform: translate(0, 0); }
            50% { transform: translate(-18px, 16px); }
        }
        @keyframes qcDriftB {
            0%, 100% { transform: translate(0, 0); }
            50% { transform: translate(16px, -14px); }
        }
        @media (prefers-reduced-motion: reduce) {
            *, *::before, *::after {
                animation-duration: 0.01ms !important;
                animation-iteration-count: 1 !important;
                transition-duration: 0.01ms !important;
            }
        }
    </style>
</head>
<body>
    <div class="qc-orb qc-orb-1"></div>
    <div class="qc-orb qc-orb-2"></div>

    <div class="card login-card p-4 p-md-5">
        <div class="text-center mb-4">
            <div class="logo-frame mb-3">
                <div class="logo-frame-inner">
                    <img src="assets/logo.png" alt="Logo Qcumber" style="width: 100%; height: 100%; object-fit: contain;">
                </div>
            </div>
            <h1 class="h4 fw-bold mb-1" style="color: #134D39;">Qcumber Web Admin</h1>
            <p class="small mb-0" style="color: #536947;">Masuk untuk mengelola data aplikasi Qcumber</p>
        </div>

        <?php if ($loggedOut): ?>
            <div class="alert alert-success py-2 small rounded-3" role="alert">
                <i class="bi bi-check-circle me-1"></i>Anda telah berhasil keluar dari sesi admin.
            </div>
        <?php endif; ?>

        <?php if ($error): ?>
            <div class="alert alert-danger py-2 small rounded-3" role="alert">
                <i class="bi bi-exclamation-circle me-1"></i><?= e($error) ?>
            </div>
        <?php endif; ?>

        <form method="POST" action="login.php" novalidate>
            <input type="hidden" name="csrf_token" value="<?= e(get_csrf_token()) ?>">

            <div class="mb-3">
                <label for="username" class="form-label fw-semibold small" style="color: #134D39;">Username Admin</label>
                <div class="input-group">
                    <span class="input-group-text"><i class="bi bi-person"></i></span>
                    <input
                        type="text"
                        class="form-control"
                        id="username"
                        name="username"
                        value="<?= e($usernameValue) ?>"
                        placeholder="Masukkan username"
                        required
                        autofocus
                    >
                </div>
            </div>

            <div class="mb-4">
                <label for="password" class="form-label fw-semibold small" style="color: #134D39;">Password</label>
                <div class="input-group">
                    <span class="input-group-text"><i class="bi bi-key"></i></span>
                    <input
                        type="password"
                        class="form-control"
                        id="password"
                        name="password"
                        placeholder="Masukkan password"
                        required
                    >
                    <button class="btn btn-outline-secondary" type="button" id="togglePassword" title="Tampilkan/Sembunyikan password" style="border-color: #D5E5CD; color: #536947;">
                        <i class="bi bi-eye" id="togglePasswordIcon"></i>
                    </button>
                </div>
            </div>

            <button type="submit" class="btn btn-qc w-100 py-2 fw-semibold">
                <i class="bi bi-box-arrow-in-right me-1"></i>Masuk ke Dashboard
            </button>
        </form>
    </div>

    <script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/js/bootstrap.bundle.min.js"></script>
    <script>
    document.getElementById('togglePassword')?.addEventListener('click', function () {
        const input = document.getElementById('password');
        const icon = document.getElementById('togglePasswordIcon');
        if (!input || !icon) return;
        const isHidden = input.type === 'password';
        input.type = isHidden ? 'text' : 'password';
        icon.className = isHidden ? 'bi bi-eye-slash' : 'bi bi-eye';
    });
    </script>
</body>
</html>
