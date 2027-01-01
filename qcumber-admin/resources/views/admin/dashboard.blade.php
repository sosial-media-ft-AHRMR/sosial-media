@extends('layouts.admin')

@section('content')
@if ($queryError)
    <div class="alert alert-warning d-flex align-items-start gap-2 shadow-sm rounded-4 mb-4 qc-animate" role="alert">
        <i class="bi bi-info-circle-fill fs-5 mt-1"></i>
        <div>
            <strong>Perhatian Skema Tabel</strong><br>
            {{ $queryError }}
        </div>
    </div>
@endif

<div class="qc-welcome-banner p-4 mb-4 d-flex flex-wrap justify-content-between align-items-center gap-3 qc-animate">
    <div>
        <div class="small text-white-50 mb-1">Selamat datang kembali, {{ session('admin_username', 'Admin') }}</div>
        <h2 class="h5 fw-bold mb-1">Ringkasan Aktivitas Aplikasi Qcumber</h2>
        <p class="small mb-0 text-white-50">Pantau data pengguna, postingan, interaksi, dan laporan masalah secara langsung.</p>
    </div>
    <div class="d-flex gap-2">
        <a href="{{ route('reports.index') }}" class="btn btn-light btn-sm fw-semibold rounded-pill px-3" style="color: var(--qc-dark);">
            <i class="bi bi-flag-fill me-1"></i>{{ number_format($pendingReports) }} Laporan Pending
        </a>
    </div>
</div>

<div class="row g-4 mb-4">
    <div class="col-sm-6 col-xl-3 qc-animate qc-delay-1">
        <div class="card stat-card h-100">
            <div class="card-body p-4 d-flex justify-content-between align-items-start">
                <div>
                    <div class="small fw-semibold text-uppercase mb-1" style="color: var(--qc-sage-text); font-size: 0.74rem; letter-spacing: 0.04em;">Total Pengguna</div>
                    <div class="display-6 fw-bold mb-1 qc-counter" style="color: var(--qc-dark);" data-target="{{ $totalUsers }}">{{ number_format($totalUsers) }}</div>
                    <a href="{{ route('users.index') }}" class="text-decoration-none small fw-medium" style="color: var(--qc-primary);">
                        Lihat Data Users <i class="bi bi-arrow-right"></i>
                    </a>
                </div>
                <div class="stat-icon" style="background-color: #E9F5E2; color: #165540;">
                    <i class="bi bi-people-fill"></i>
                </div>
            </div>
        </div>
    </div>

    <div class="col-sm-6 col-xl-3 qc-animate qc-delay-2">
        <div class="card stat-card h-100">
            <div class="card-body p-4 d-flex justify-content-between align-items-start">
                <div>
                    <div class="small fw-semibold text-uppercase mb-1" style="color: var(--qc-sage-text); font-size: 0.74rem; letter-spacing: 0.04em;">Total Postingan</div>
                    <div class="display-6 fw-bold mb-1 qc-counter" style="color: var(--qc-dark);" data-target="{{ $totalPosts }}">{{ number_format($totalPosts) }}</div>
                    <a href="{{ route('posts.index') }}" class="text-decoration-none small fw-medium" style="color: var(--qc-teal);">
                        Kelola Postingan <i class="bi bi-arrow-right"></i>
                    </a>
                </div>
                <div class="stat-icon" style="background-color: #E3F2EF; color: #2C7769;">
                    <i class="bi bi-images"></i>
                </div>
            </div>
        </div>
    </div>

    <div class="col-sm-6 col-xl-3 qc-animate qc-delay-3">
        <div class="card stat-card h-100">
            <div class="card-body p-4 d-flex justify-content-between align-items-start">
                <div>
                    <div class="small fw-semibold text-uppercase mb-1" style="color: var(--qc-sage-text); font-size: 0.74rem; letter-spacing: 0.04em;">Total Like / Komentar</div>
                    <div class="display-6 fw-bold mb-1 qc-counter" style="color: var(--qc-dark);" data-target="{{ $totalInteraksi }}">{{ number_format($totalInteraksi) }}</div>
                    <div class="small" style="color: var(--qc-sage-text);">
                        {{ number_format($totalLikes) }} Like &bull; {{ number_format($totalComments) }} Komentar
                    </div>
                </div>
                <div class="stat-icon" style="background-color: #FCE9EA; color: #C94A56;">
                    <i class="bi bi-heart-fill"></i>
                </div>
            </div>
        </div>
    </div>

    <div class="col-sm-6 col-xl-3 qc-animate qc-delay-4">
        <div class="card stat-card h-100">
            <div class="card-body p-4 d-flex justify-content-between align-items-start">
                <div>
                    <div class="small fw-semibold text-uppercase mb-1" style="color: var(--qc-sage-text); font-size: 0.74rem; letter-spacing: 0.04em;">Total Laporan Masuk</div>
                    <div class="display-6 fw-bold mb-1 qc-counter" style="color: var(--qc-dark);" data-target="{{ $totalReports }}">{{ number_format($totalReports) }}</div>
                    <a href="{{ route('reports.index') }}" class="text-decoration-none small fw-medium" style="color: #8A6116;">
                        {{ number_format($pendingReports) }} Pending <i class="bi bi-arrow-right"></i>
                    </a>
                </div>
                <div class="stat-icon" style="background-color: #FDF3DC; color: #B47814;">
                    <i class="bi bi-flag-fill"></i>
                </div>
            </div>
        </div>
    </div>
</div>

<div class="card table-card qc-animate qc-delay-5">
    <div class="card-header bg-transparent border-bottom py-3 px-4" style="border-color: var(--qc-border) !important;">
        <h2 class="h6 fw-bold mb-0" style="color: var(--qc-dark);"><i class="bi bi-grid-fill me-2" style="color: var(--qc-cucumber);"></i>Menu Pengelolaan Data Database</h2>
    </div>
    <div class="card-body p-4">
        <div class="row g-3">
            <div class="col-md-4">
                <div class="qc-menu-tile p-3 h-100 d-flex flex-column justify-content-between">
                    <div>
                        <h3 class="h6 fw-bold mb-1" style="color: var(--qc-dark);"><i class="bi bi-people-fill me-1" style="color: var(--qc-primary);"></i> Data Users</h3>
                        <p class="small mb-3" style="color: var(--qc-sage-text);">
                            Menampilkan daftar pengguna terdaftar beserta UID, nama, username, email, dan tanggal daftar.
                        </p>
                    </div>
                    <a href="{{ route('users.index') }}" class="btn btn-sm btn-qc align-self-start px-3">Buka Data Users</a>
                </div>
            </div>
            <div class="col-md-4">
                <div class="qc-menu-tile p-3 h-100 d-flex flex-column justify-content-between">
                    <div>
                        <h3 class="h6 fw-bold mb-1" style="color: var(--qc-dark);"><i class="bi bi-images me-1" style="color: var(--qc-teal);"></i> Data Postingan</h3>
                        <p class="small mb-3" style="color: var(--qc-sage-text);">
                            Memantau postingan pengguna (penulis, caption, lokasi, waktu) serta melakukan penghapusan konten.
                        </p>
                    </div>
                    <a href="{{ route('posts.index') }}" class="btn btn-sm btn-qc align-self-start px-3">Buka Data Postingan</a>
                </div>
            </div>
            <div class="col-md-4">
                <div class="qc-menu-tile p-3 h-100 d-flex flex-column justify-content-between">
                    <div>
                        <h3 class="h6 fw-bold mb-1" style="color: var(--qc-dark);"><i class="bi bi-flag-fill me-1" style="color: #B47814;"></i> Data Laporan Masalah</h3>
                        <p class="small mb-3" style="color: var(--qc-sage-text);">
                            Meninjau laporan masalah berdasarkan kategori dan mengubah status (Pending, Diproses, Selesai).
                        </p>
                    </div>
                    <a href="{{ route('reports.index') }}" class="btn btn-sm btn-qc align-self-start px-3">Buka Laporan Masalah</a>
                </div>
            </div>
        </div>
    </div>
</div>
@endsection
