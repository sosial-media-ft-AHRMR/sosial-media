<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>{{ $pageTitle ?? 'Dashboard Admin' }} - Qcumber Web Admin</title>
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=Poppins:wght@400;500;600;700&display=swap" rel="stylesheet">
    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
    <link href="https://cdn.jsdelivr.net/npm/bootstrap-icons@1.11.3/font/bootstrap-icons.min.css" rel="stylesheet">
    <style>
        :root {
            --qc-dark: #134D39;
            --qc-primary: #165540;
            --qc-teal: #2C7769;
            --qc-sage-text: #536947;
            --qc-cucumber: #82A86C;
            --qc-light-sage: #AED09B;
            --qc-lime: #C7E39F;
            --qc-soft-surface: #F3F8F1;
            --qc-tint: #E9F5E2;
            --qc-border: rgba(174, 208, 155, 0.55);
            --qc-shadow: 0 10px 30px rgba(22, 85, 64, 0.07);
        }

        * {
            font-family: 'Poppins', system-ui, -apple-system, sans-serif;
        }

        body {
            background:
                radial-gradient(circle at 92% 8%, rgba(134, 171, 115, 0.28) 0%, rgba(255, 255, 255, 0) 42%),
                linear-gradient(35deg, #FFFFFF 0%, #F3F8F1 52%, #E3F0DA 100%);
            background-attachment: fixed;
            color: #1A2B22;
            min-height: 100vh;
            overflow-x: hidden;
        }

        .sidebar {
            background: linear-gradient(175deg, var(--qc-dark) 0%, var(--qc-primary) 54%, var(--qc-teal) 100%);
            min-height: 100vh;
            color: #FFFFFF;
            position: relative;
            overflow: hidden;
            box-shadow: 6px 0 28px rgba(19, 77, 57, 0.14);
        }
        .sidebar::before {
            content: '';
            position: absolute;
            width: 240px;
            height: 240px;
            border-radius: 50%;
            background: radial-gradient(circle, rgba(199, 227, 159, 0.22) 0%, rgba(199, 227, 159, 0) 70%);
            top: -70px;
            right: -90px;
            pointer-events: none;
            animation: qcFloatSlow 7s ease-in-out infinite;
        }
        .sidebar::after {
            content: '';
            position: absolute;
            width: 200px;
            height: 200px;
            border-radius: 50%;
            background: radial-gradient(circle, rgba(174, 208, 155, 0.15) 0%, rgba(174, 208, 155, 0) 70%);
            bottom: -60px;
            left: -70px;
            pointer-events: none;
        }

        .sidebar .brand-box {
            border-bottom: 1px solid rgba(255, 255, 255, 0.15);
            position: relative;
            z-index: 1;
        }

        .qc-logo-ring {
            width: 42px;
            height: 42px;
            padding: 2px;
            border-radius: 13px;
            background: linear-gradient(180deg, var(--qc-lime) 0%, var(--qc-light-sage) 100%);
            display: inline-flex;
            align-items: center;
            justify-content: center;
            box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
            transition: transform 0.3s cubic-bezier(0.34, 1.56, 0.64, 1);
            flex-shrink: 0;
        }
        .brand-box:hover .qc-logo-ring {
            transform: rotate(-4deg) scale(1.06);
        }
        .qc-logo-inner {
            width: 100%;
            height: 100%;
            background: #FFFFFF;
            border-radius: 11px;
            padding: 4px;
            display: flex;
            align-items: center;
            justify-content: center;
        }

        .sidebar .nav {
            position: relative;
            z-index: 1;
        }
        .sidebar .nav-link {
            color: rgba(255, 255, 255, 0.85);
            border-radius: 12px;
            padding: 0.72rem 0.95rem;
            font-weight: 500;
            font-size: 0.92rem;
            display: flex;
            align-items: center;
            transition: transform 0.22s ease, background-color 0.22s ease, color 0.22s ease, box-shadow 0.22s ease;
        }
        .sidebar .nav-link i {
            transition: transform 0.22s ease;
        }
        .sidebar .nav-link:hover {
            background-color: rgba(255, 255, 255, 0.13);
            color: #FFFFFF;
            transform: translateX(5px);
        }
        .sidebar .nav-link:hover i {
            transform: scale(1.12);
        }
        .sidebar .nav-link.active {
            background: linear-gradient(135deg, var(--qc-lime) 0%, var(--qc-light-sage) 100%);
            color: var(--qc-dark);
            font-weight: 600;
            box-shadow: 0 6px 16px rgba(19, 77, 57, 0.24);
        }

        .topbar {
            background: rgba(255, 255, 255, 0.82);
            backdrop-filter: blur(12px);
            -webkit-backdrop-filter: blur(12px);
            border-bottom: 1px solid var(--qc-border);
            position: sticky;
            top: 0;
            z-index: 10;
        }

        .qc-status-pill {
            display: inline-flex;
            align-items: center;
            gap: 0.45rem;
            padding: 0.45rem 0.9rem;
            border-radius: 999px;
            font-size: 0.8rem;
            font-weight: 600;
        }
        .qc-status-pill.online {
            background-color: var(--qc-tint);
            color: var(--qc-primary);
            border: 1px solid var(--qc-light-sage);
        }
        .qc-status-pill.offline {
            background-color: #FEECEC;
            color: #B42318;
            border: 1px solid #FECDCA;
        }
        .qc-pulse-dot {
            width: 8px;
            height: 8px;
            border-radius: 50%;
            display: inline-block;
            position: relative;
        }
        .qc-status-pill.online .qc-pulse-dot {
            background-color: #16A34A;
            box-shadow: 0 0 0 0 rgba(22, 163, 74, 0.55);
            animation: qcPulseDot 1.8s infinite;
        }
        .qc-status-pill.offline .qc-pulse-dot {
            background-color: #DC2626;
        }

        .stat-card {
            background: rgba(255, 255, 255, 0.92);
            backdrop-filter: blur(8px);
            border: 1px solid var(--qc-border);
            border-radius: 18px;
            box-shadow: var(--qc-shadow);
            position: relative;
            overflow: hidden;
            transition: transform 0.28s cubic-bezier(0.22, 1, 0.36, 1), box-shadow 0.28s ease, border-color 0.28s ease;
        }
        .stat-card::after {
            content: '';
            position: absolute;
            left: 0;
            right: 0;
            bottom: 0;
            height: 3px;
            background: linear-gradient(90deg, var(--qc-primary), var(--qc-lime));
            transform: scaleX(0);
            transform-origin: left;
            transition: transform 0.3s ease;
        }
        .stat-card:hover {
            transform: translateY(-5px);
            box-shadow: 0 16px 34px rgba(22, 85, 64, 0.12);
            border-color: var(--qc-cucumber);
        }
        .stat-card:hover::after {
            transform: scaleX(1);
        }

        .stat-icon {
            width: 52px;
            height: 52px;
            border-radius: 15px;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            font-size: 1.4rem;
            transition: transform 0.28s cubic-bezier(0.34, 1.56, 0.64, 1);
        }
        .stat-card:hover .stat-icon {
            transform: scale(1.1) rotate(-4deg);
        }

        .table-card {
            background: rgba(255, 255, 255, 0.94);
            backdrop-filter: blur(8px);
            border: 1px solid var(--qc-border);
            border-radius: 18px;
            box-shadow: var(--qc-shadow);
            overflow: hidden;
        }
        .table thead th {
            background: linear-gradient(180deg, #EAF4E4 0%, #E1EED8 100%);
            color: var(--qc-dark);
            font-weight: 600;
            font-size: 0.84rem;
            text-transform: uppercase;
            letter-spacing: 0.03em;
            border-bottom: 1px solid var(--qc-border);
            padding-top: 0.9rem;
            padding-bottom: 0.9rem;
            white-space: nowrap;
        }
        .table tbody tr {
            transition: background-color 0.18s ease;
        }
        .table-hover > tbody > tr:hover > * {
            --bs-table-bg-state: rgba(199, 227, 159, 0.18);
        }

        .qc-menu-tile {
            background: linear-gradient(145deg, #FFFFFF 0%, #F7FBF4 100%);
            border: 1px solid var(--qc-border) !important;
            border-radius: 16px !important;
            transition: transform 0.25s ease, box-shadow 0.25s ease, border-color 0.25s ease;
        }
        .qc-menu-tile:hover {
            transform: translateY(-4px);
            border-color: var(--qc-cucumber) !important;
            box-shadow: 0 12px 24px rgba(22, 85, 64, 0.09);
        }

        .qc-welcome-banner {
            background: linear-gradient(115deg, var(--qc-primary) 0%, var(--qc-teal) 60%, var(--qc-cucumber) 100%);
            border-radius: 18px;
            color: #FFFFFF;
            position: relative;
            overflow: hidden;
            box-shadow: 0 12px 28px rgba(22, 85, 64, 0.16);
        }
        .qc-welcome-banner::after {
            content: '';
            position: absolute;
            width: 220px;
            height: 220px;
            border-radius: 50%;
            background: radial-gradient(circle, rgba(199, 227, 159, 0.28) 0%, rgba(199, 227, 159, 0) 70%);
            top: -80px;
            right: -40px;
            pointer-events: none;
        }

        .btn-qc {
            background: linear-gradient(135deg, var(--qc-primary) 0%, var(--qc-teal) 100%);
            border: none;
            color: #FFFFFF;
            font-weight: 500;
            border-radius: 10px;
            transition: transform 0.18s ease, box-shadow 0.18s ease, filter 0.18s ease;
        }
        .btn-qc:hover {
            color: #FFFFFF;
            filter: brightness(1.06);
            transform: translateY(-1px);
            box-shadow: 0 6px 16px rgba(22, 85, 64, 0.22);
        }
        .btn-qc:active {
            transform: translateY(0);
        }

        .form-control:focus,
        .form-select:focus {
            border-color: var(--qc-cucumber);
            box-shadow: 0 0 0 0.22rem rgba(130, 168, 108, 0.25);
        }

        .qc-chip {
            background-color: var(--qc-tint);
            color: var(--qc-primary);
            border: 1px solid rgba(174, 208, 155, 0.65);
            border-radius: 999px;
            padding: 0.25rem 0.65rem;
            font-size: 0.78rem;
            font-weight: 500;
            display: inline-block;
        }

        @keyframes qcFadeSlideUp {
            from { opacity: 0; transform: translateY(16px); }
            to { opacity: 1; transform: translateY(0); }
        }
        @keyframes qcPulseDot {
            0% { box-shadow: 0 0 0 0 rgba(22, 163, 74, 0.55); }
            70% { box-shadow: 0 0 0 7px rgba(22, 163, 74, 0); }
            100% { box-shadow: 0 0 0 0 rgba(22, 163, 74, 0); }
        }
        @keyframes qcFloatSlow {
            0%, 100% { transform: translateY(0px) scale(1); }
            50% { transform: translateY(10px) scale(1.04); }
        }

        .qc-animate { animation: qcFadeSlideUp 0.52s cubic-bezier(0.22, 1, 0.36, 1) both; }
        .qc-delay-1 { animation-delay: 0.05s; }
        .qc-delay-2 { animation-delay: 0.12s; }
        .qc-delay-3 { animation-delay: 0.19s; }
        .qc-delay-4 { animation-delay: 0.26s; }
        .qc-delay-5 { animation-delay: 0.33s; }

        .qc-table-animate tbody tr { animation: qcFadeSlideUp 0.42s cubic-bezier(0.22, 1, 0.36, 1) both; }
        .qc-table-animate tbody tr:nth-child(1) { animation-delay: 0.04s; }
        .qc-table-animate tbody tr:nth-child(2) { animation-delay: 0.08s; }
        .qc-table-animate tbody tr:nth-child(3) { animation-delay: 0.12s; }
        .qc-table-animate tbody tr:nth-child(4) { animation-delay: 0.16s; }
        .qc-table-animate tbody tr:nth-child(5) { animation-delay: 0.20s; }
        .qc-table-animate tbody tr:nth-child(n+6) { animation-delay: 0.24s; }

        .qc-bell-btn {
            width: 42px;
            height: 42px;
            border-radius: 12px;
            background-color: var(--qc-tint);
            color: var(--qc-primary);
            border: 1px solid var(--qc-border);
            display: inline-flex;
            align-items: center;
            justify-content: center;
            position: relative;
            transition: transform 0.2s ease, background-color 0.2s ease, box-shadow 0.2s ease;
        }
        .qc-bell-btn:hover {
            background-color: var(--qc-light-sage);
            color: var(--qc-dark);
            transform: translateY(-1px);
            box-shadow: 0 6px 14px rgba(22, 85, 64, 0.14);
        }
        .qc-bell-ring {
            animation: qcBellSwing 2.6s ease-in-out infinite;
            transform-origin: top center;
        }
        @keyframes qcBellSwing {
            0%, 82%, 100% { transform: rotate(0deg); }
            85% { transform: rotate(14deg); }
            89% { transform: rotate(-12deg); }
            93% { transform: rotate(8deg); }
            96% { transform: rotate(-6deg); }
        }
        .qc-notif-badge {
            position: absolute;
            top: -5px;
            right: -5px;
            min-width: 20px;
            height: 20px;
            padding: 0 5px;
            border-radius: 999px;
            background: #DC3545;
            color: #FFFFFF;
            font-size: 0.68rem;
            font-weight: 700;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            border: 2px solid #FFFFFF;
        }
        .qc-notif-dropdown {
            width: 360px;
            max-width: 92vw;
            border-radius: 18px;
            border: 1px solid var(--qc-border);
            box-shadow: 0 18px 42px rgba(19, 77, 57, 0.16);
            overflow: hidden;
            padding: 0;
        }
        .qc-notif-item { transition: background-color 0.18s ease; }
        .qc-notif-item:hover { background-color: var(--qc-soft-surface); }
        .qc-notif-unread { background-color: rgba(199, 227, 159, 0.16); }
        .qc-notif-row {
            animation: qcFadeSlideUp 0.42s cubic-bezier(0.22, 1, 0.36, 1) both;
            transition: background-color 0.18s ease;
        }
        .qc-notif-row:hover { background-color: rgba(199, 227, 159, 0.14); }

        @media (prefers-reduced-motion: reduce) {
            *, *::before, *::after {
                animation-duration: 0.01ms !important;
                animation-iteration-count: 1 !important;
                transition-duration: 0.01ms !important;
            }
        }
        @media (max-width: 991.98px) {
            .sidebar { min-height: auto; }
        }
    </style>
    @stack('styles')
</head>
<body>
<div class="container-fluid">
    <div class="row">
        <aside class="col-lg-2 col-md-3 px-3 py-4 sidebar d-flex flex-column">
            <div class="brand-box pb-3 mb-3 d-flex align-items-center gap-2">
                <span class="qc-logo-ring">
                    <span class="qc-logo-inner">
                        <img src="{{ asset('assets/logo.png') }}" alt="Logo Qcumber" style="width: 100%; height: 100%; object-fit: contain;">
                    </span>
                </span>
                <div>
                    <div class="fw-bold fs-5 lh-1">Qcumber</div>
                    <small class="text-white-50" style="font-size: 0.72rem;">Web Admin Panel</small>
                </div>
            </div>

            <nav class="nav flex-column gap-2 mb-auto">
                <a class="nav-link {{ ($activePage ?? '') === 'dashboard' ? 'active' : '' }}" href="{{ route('dashboard') }}">
                    <i class="bi bi-speedometer2 me-2"></i>Dashboard
                </a>
                <a class="nav-link {{ ($activePage ?? '') === 'users' ? 'active' : '' }}" href="{{ route('users.index') }}">
                    <i class="bi bi-people me-2"></i>Data Users
                </a>
                <a class="nav-link {{ ($activePage ?? '') === 'posts' ? 'active' : '' }}" href="{{ route('posts.index') }}">
                    <i class="bi bi-images me-2"></i>Data Postingan
                </a>
                <a class="nav-link {{ ($activePage ?? '') === 'reports' ? 'active' : '' }}" href="{{ route('reports.index') }}">
                    <i class="bi bi-flag me-2"></i>Laporan Masalah
                </a>
                <a class="nav-link {{ ($activePage ?? '') === 'notifications' ? 'active' : '' }} justify-content-between" href="{{ route('notifications.index') }}">
                    <span><i class="bi bi-bell me-2"></i>Notifikasi</span>
                    @if ($unreadNotifCount > 0)
                        <span class="badge rounded-pill {{ ($activePage ?? '') === 'notifications' ? 'bg-dark text-white' : 'bg-danger' }}" style="font-size: 0.7rem;">
                            {{ $unreadNotifCount > 99 ? '99+' : $unreadNotifCount }}
                        </span>
                    @endif
                </a>
            </nav>

            <div class="pt-3 mt-4 border-top border-white border-opacity-10 position-relative" style="z-index: 1;">
                <div class="small text-white-50 mb-2">
                    <i class="bi bi-person-circle me-1"></i>Login: <strong class="text-white">{{ $adminName }}</strong>
                </div>
                <form method="POST" action="{{ route('logout') }}">
                    @csrf
                    <button type="submit" class="btn btn-outline-light btn-sm w-100 rounded-3">
                        <i class="bi bi-box-arrow-right me-1"></i>Logout
                    </button>
                </form>
            </div>
        </aside>

        <main class="col-lg-10 col-md-9 px-0 d-flex flex-column min-vh-100">
            <header class="topbar px-4 py-3 d-flex justify-content-between align-items-center">
                <div>
                    <h1 class="h4 mb-0 fw-bold" style="color: var(--qc-dark);">{{ $pageTitle ?? 'Dashboard Admin' }}</h1>
                </div>
                <div class="d-flex align-items-center gap-3">
                    <div class="dropdown">
                        <button
                            class="qc-bell-btn"
                            type="button"
                            id="qcNotifDropdownBtn"
                            data-bs-toggle="dropdown"
                            aria-expanded="false"
                            aria-label="Notifikasi"
                            title="Notifikasi Admin"
                        >
                            <i class="bi bi-bell-fill {{ $unreadNotifCount > 0 ? 'qc-bell-ring' : '' }}"></i>
                            @if ($unreadNotifCount > 0)
                                <span class="qc-notif-badge">{{ $unreadNotifCount > 99 ? '99+' : $unreadNotifCount }}</span>
                            @endif
                        </button>

                        <div class="dropdown-menu dropdown-menu-end qc-notif-dropdown mt-2" aria-labelledby="qcNotifDropdownBtn">
                            <div class="px-3 py-2 d-flex justify-content-between align-items-center border-bottom" style="background-color: var(--qc-soft-surface); border-color: var(--qc-border) !important;">
                                <span class="fw-semibold small" style="color: var(--qc-dark);">
                                    Notifikasi ({{ $unreadNotifCount }} baru)
                                </span>
                                @if ($unreadNotifCount > 0)
                                    <form method="POST" action="{{ route('notifications.markRead') }}" class="d-inline">
                                        @csrf
                                        <input type="hidden" name="action" value="mark_all_read">
                                        <input type="hidden" name="redirect_to" value="{{ $activePage ?? 'dashboard' }}">
                                        <button type="submit" class="btn btn-link btn-sm p-0 text-decoration-none fw-medium" style="color: var(--qc-primary); font-size: 0.75rem;">
                                            Tandai dibaca
                                        </button>
                                    </form>
                                @endif
                            </div>

                            @if (empty($dropdownNotifications))
                                <div class="px-3 py-4 text-center small" style="color: var(--qc-sage-text);">
                                    <i class="bi bi-bell-slash d-block fs-4 mb-1"></i>
                                    Belum ada notifikasi baru.
                                </div>
                            @else
                                <div style="max-height: 340px; overflow-y: auto;">
                                    @foreach ($dropdownNotifications as $dn)
                                        <a
                                            href="{{ route('notifications.open', ['open_key' => $dn['key'], 'go' => $dn['route_key']]) }}"
                                            class="dropdown-item qc-notif-item px-3 py-2 border-bottom text-wrap {{ !empty($dn['is_unread']) ? 'qc-notif-unread' : '' }}"
                                            style="border-color: rgba(174, 208, 155, 0.3) !important;"
                                        >
                                            <div class="d-flex align-items-center gap-2">
                                                @if (!empty($dn['is_unread']))
                                                    <span class="rounded-circle flex-shrink-0" style="width: 7px; height: 7px; background-color: #165540;"></span>
                                                @else
                                                    <span class="flex-shrink-0" style="width: 7px;"></span>
                                                @endif

                                                <span
                                                    class="rounded-circle d-inline-flex align-items-center justify-content-center flex-shrink-0"
                                                    style="width: 34px; height: 34px; background-color: {{ $dn['icon_bg'] }}; color: {{ $dn['icon_color'] }}; overflow: hidden;"
                                                >
                                                    @if (!empty($dn['actor_avatar']))
                                                        <img src="{{ $dn['actor_avatar'] }}" alt="" style="width: 100%; height: 100%; object-fit: cover;">
                                                    @else
                                                        <i class="bi {{ $dn['icon'] }} small"></i>
                                                    @endif
                                                </span>

                                                <div class="flex-grow-1 min-w-0">
                                                    <div style="font-size: 0.78rem; color: var(--qc-dark); line-height: 1.3;">
                                                        <strong>{{ $dn['actor_handle'] }}</strong> {{ $dn['action_text'] }}
                                                    </div>
                                                    <div class="text-muted mt-1" style="font-size: 0.7rem;">{{ $dn['relative_time'] ?? '' }}</div>
                                                </div>

                                                @if (!empty($dn['post_image']))
                                                    <img
                                                        src="{{ $dn['post_image'] }}"
                                                        alt=""
                                                        class="rounded-2 flex-shrink-0"
                                                        style="width: 36px; height: 36px; object-fit: cover; border: 1px solid var(--qc-border);"
                                                    >
                                                @endif
                                            </div>
                                        </a>
                                    @endforeach
                                </div>
                            @endif

                            <div class="p-2 text-center" style="background-color: #FFFFFF;">
                                <a href="{{ route('notifications.index') }}" class="small fw-semibold text-decoration-none" style="color: var(--qc-primary);">
                                    Lihat Semua Notifikasi <i class="bi bi-arrow-right"></i>
                                </a>
                            </div>
                        </div>
                    </div>

                    <span class="qc-status-pill {{ $dbError ? 'offline' : 'online' }}">
                        <span class="qc-pulse-dot"></span>
                        <i class="bi bi-database"></i>
                        {{ $dbError ? 'DB Offline' : 'DB Terhubung' }}
                    </span>
                </div>
            </header>

            <div class="p-4 flex-grow-1">
                @if (!empty($dbError))
                    <div class="alert alert-danger d-flex align-items-start gap-2 shadow-sm rounded-4 qc-animate" role="alert">
                        <i class="bi bi-exclamation-triangle-fill fs-5 mt-1"></i>
                        <div>
                            <strong>Database Belum Terhubung</strong><br>
                            {{ $dbError }}
                        </div>
                    </div>
                @endif

                @yield('content')
            </div>

            <footer class="px-4 py-3 small border-top" style="background: rgba(255, 255, 255, 0.72); border-color: var(--qc-border) !important; color: var(--qc-sage-text);">
                <div class="d-flex flex-wrap justify-content-between align-items-center gap-2">
                    <span><strong style="color: var(--qc-primary);">Qcumber</strong> Web Admin &mdash; A fresh slice of life</span>
                    <span>Laravel 9 + MySQL + Bootstrap 5</span>
                </div>
            </footer>
        </main>
    </div>
</div>
<script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/js/bootstrap.bundle.min.js"></script>
<script>
document.addEventListener('DOMContentLoaded', function () {
    const counters = document.querySelectorAll('.qc-counter[data-target]');
    const prefersReducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    counters.forEach(function (el) {
        const target = parseInt(el.getAttribute('data-target') || '0', 10);
        if (isNaN(target) || target <= 0 || prefersReducedMotion) {
            el.textContent = isNaN(target) ? '0' : target.toLocaleString('id-ID');
            return;
        }

        const duration = 650;
        const startTime = performance.now();

        function step(now) {
            const elapsed = now - startTime;
            const progress = Math.min(elapsed / duration, 1);
            const eased = 1 - Math.pow(1 - progress, 3);
            const current = Math.round(eased * target);
            el.textContent = current.toLocaleString('id-ID');
            if (progress < 1) {
                requestAnimationFrame(step);
            }
        }

        requestAnimationFrame(step);
    });
});
</script>
@stack('scripts')
</body>
</html>
