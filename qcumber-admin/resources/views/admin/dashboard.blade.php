@extends('layouts.admin')

@push('styles')
<style>
    .qc-kpi-card {
        background: rgba(255, 255, 255, 0.94);
        border: 1px solid var(--qc-border);
        border-radius: 18px;
        box-shadow: var(--qc-shadow);
        padding: 1.05rem 1.15rem;
        height: 100%;
        position: relative;
        overflow: hidden;
        transition: transform 0.25s ease, box-shadow 0.25s ease, border-color 0.25s ease;
    }
    .qc-kpi-card:hover {
        transform: translateY(-4px);
        border-color: var(--qc-cucumber);
        box-shadow: 0 16px 32px rgba(22, 85, 64, 0.11);
    }
    .qc-kpi-value {
        font-size: 1.65rem;
        font-weight: 700;
        color: var(--qc-dark);
        line-height: 1.15;
    }
    .qc-sparkline {
        width: 100%;
        height: 36px;
        display: block;
    }
    .qc-range-btn {
        border: 1px solid var(--qc-border);
        background: #FFFFFF;
        color: var(--qc-sage-text);
        font-size: 0.74rem;
        font-weight: 600;
        padding: 0.28rem 0.72rem;
        border-radius: 999px;
        transition: all 0.2s ease;
    }
    .qc-range-btn:hover {
        background: var(--qc-soft-surface);
        color: var(--qc-dark);
    }
    .qc-range-btn.active {
        background: linear-gradient(135deg, var(--qc-primary) 0%, var(--qc-teal) 100%);
        color: #FFFFFF;
        border-color: transparent;
    }
    .qc-peak-pill {
        background: var(--qc-tint);
        border: 1px solid var(--qc-light-sage);
        color: var(--qc-dark);
        font-size: 0.74rem;
        font-weight: 600;
        padding: 0.25rem 0.75rem;
        border-radius: 999px;
        display: inline-flex;
        align-items: center;
        gap: 0.4rem;
    }
    .qc-health-row {
        background: var(--qc-soft-surface);
        border: 1px solid rgba(174, 208, 155, 0.45);
        border-radius: 13px;
        padding: 0.68rem 0.85rem;
    }
</style>
@endpush

@section('content')
@if (session('flash_success'))
    <div class="alert alert-success alert-dismissible fade show shadow-sm rounded-4 mb-3 qc-animate" role="alert">
        <i class="bi bi-check-circle-fill me-2"></i>{{ session('flash_success') }}
        <button type="button" class="btn-close" data-bs-dismiss="alert" aria-label="Tutup"></button>
    </div>
@endif

@if (session('flash_error'))
    <div class="alert alert-danger alert-dismissible fade show shadow-sm rounded-4 mb-3 qc-animate" role="alert">
        <i class="bi bi-exclamation-triangle-fill me-2"></i>{{ session('flash_error') }}
        <button type="button" class="btn-close" data-bs-dismiss="alert" aria-label="Tutup"></button>
    </div>
@endif

@if (!($fbSyncConfigured ?? false))
    <div class="alert alert-warning d-flex flex-wrap justify-content-between align-items-center gap-3 shadow-sm rounded-4 mb-4 qc-animate" role="alert">
        <div class="d-flex align-items-start gap-2">
            <i class="bi bi-cloud-slash-fill fs-5 mt-1"></i>
            <div>
                <strong>Koneksi Sinkronisasi Cloud Firestore Belum Dihubungkan</strong><br>
                <span class="small">Aplikasi Qcumber di HP Anda menyimpan postingan, user, dan interaksi terbaru di Cloud Firestore. Hubungkan akun Firebase sekali saja agar data Web Admin 100% sama persis dengan HP Anda.</span>
            </div>
        </div>
        <a href="{{ route('admin.system') }}#firebase-connect-box" class="btn btn-sm btn-qc px-3 rounded-pill">
            <i class="bi bi-plug-fill me-1"></i>Hubungkan Firebase Sekarang
        </a>
    </div>
@endif

@if ($queryError)
    <div class="alert alert-warning d-flex align-items-start gap-2 shadow-sm rounded-4 mb-4 qc-animate" role="alert">
        <i class="bi bi-info-circle-fill fs-5 mt-1"></i>
        <div>
            <strong>Perhatian Skema Tabel</strong><br>
            {{ $queryError }}
        </div>
    </div>
@endif

<!-- Banner Ringkas Qcumber -->
<div class="qc-welcome-banner p-3 px-4 mb-4 d-flex flex-wrap justify-content-between align-items-center gap-3 qc-animate">
    <div>
        <div class="small text-white-50">Selamat datang kembali, {{ session('admin_username', 'Admin') }}</div>
        <h2 class="h5 fw-bold mb-1">Ringkasan Aktivitas Aplikasi Qcumber</h2>
        <p class="small mb-0 text-white-50">Pantau pengguna, unggahan konten &amp; cerita, tren interaksi, antrean moderasi, serta push notifikasi mobile secara real-time.</p>
    </div>
    <div class="d-flex flex-wrap gap-2">
        <form method="POST" action="{{ route('admin.syncFirebase') }}" class="d-inline">
            @csrf
            <input type="hidden" name="redirect_to" value="dashboard">
            <button type="submit" class="btn btn-sm rounded-pill px-3 fw-semibold" style="background: rgba(255, 255, 255, 0.2); color: #FFFFFF; border: 1px solid rgba(255,255,255,0.32);">
                <i class="bi bi-arrow-repeat me-1"></i>Sinkronkan Firestore
            </button>
        </form>
        <a href="{{ route('stories.index') }}" class="btn btn-sm rounded-pill px-3 fw-semibold" style="background: rgba(255, 255, 255, 0.16); color: #FFFFFF; border: 1px solid rgba(255,255,255,0.28);">
            <i class="bi bi-play-circle me-1"></i>{{ number_format($totalStories) }} Stories
        </a>
        <a href="{{ route('reports.index') }}" class="btn btn-light btn-sm fw-semibold rounded-pill px-3" style="color: var(--qc-dark);">
            <i class="bi bi-flag-fill me-1"></i>{{ number_format($pendingReports) }} Laporan Pending
        </a>
    </div>
</div>

<!-- Row 1: 5 KPI Summary Cards dengan Sparkline -->
<div class="row row-cols-1 row-cols-sm-2 row-cols-xl-5 g-3 mb-4">
    <div class="col qc-animate qc-delay-1">
        <div class="qc-kpi-card d-flex flex-column justify-content-between">
            <div class="d-flex justify-content-between align-items-start mb-2">
                <div>
                    <div class="small fw-semibold text-uppercase" style="color: var(--qc-sage-text); font-size: 0.69rem; letter-spacing: 0.04em;">Total Pengguna</div>
                    <div class="qc-kpi-value mt-1 qc-counter" data-target="{{ $totalUsers }}">{{ number_format($totalUsers) }}</div>
                </div>
                <div class="stat-icon" style="background-color: #E9F5E2; color: #165540;">
                    <i class="bi bi-people-fill"></i>
                </div>
            </div>
            <svg class="qc-sparkline my-1" viewBox="0 0 180 36" preserveAspectRatio="none">
                <defs>
                    <linearGradient id="spark1" x1="0" y1="0" x2="0" y2="1">
                        <stop offset="0%" stop-color="#165540" stop-opacity="0.28"/>
                        <stop offset="100%" stop-color="#165540" stop-opacity="0"/>
                    </linearGradient>
                </defs>
                <path d="M0,30 Q30,24 55,26 T110,16 T155,10 L180,6 L180,36 L0,36 Z" fill="url(#spark1)"/>
                <path d="M0,30 Q30,24 55,26 T110,16 T155,10 L180,6" fill="none" stroke="#165540" stroke-width="2.2" stroke-linecap="round"/>
            </svg>
            <div class="d-flex justify-content-between align-items-center pt-1" style="font-size: 0.72rem;">
                <span style="color: var(--qc-sage-text);"><strong style="color: var(--qc-primary);">{{ number_format($usersWithFcm) }}</strong> FCM siap</span>
                <a href="{{ route('users.index') }}" class="text-decoration-none fw-semibold" style="color: var(--qc-primary);">Detail <i class="bi bi-arrow-right"></i></a>
            </div>
        </div>
    </div>

    <div class="col qc-animate qc-delay-2">
        <div class="qc-kpi-card d-flex flex-column justify-content-between">
            <div class="d-flex justify-content-between align-items-start mb-2">
                <div>
                    <div class="small fw-semibold text-uppercase" style="color: var(--qc-sage-text); font-size: 0.69rem; letter-spacing: 0.04em;">Unggahan Konten</div>
                    <div class="qc-kpi-value mt-1 qc-counter" data-target="{{ $totalPosts }}">{{ number_format($totalPosts) }}</div>
                </div>
                <div class="stat-icon" style="background-color: #E3F2EF; color: #2C7769;">
                    <i class="bi bi-images"></i>
                </div>
            </div>
            <svg class="qc-sparkline my-1" viewBox="0 0 180 36" preserveAspectRatio="none">
                <defs>
                    <linearGradient id="spark2" x1="0" y1="0" x2="0" y2="1">
                        <stop offset="0%" stop-color="#2C7769" stop-opacity="0.28"/>
                        <stop offset="100%" stop-color="#2C7769" stop-opacity="0"/>
                    </linearGradient>
                </defs>
                <path d="M0,28 Q28,31 58,20 T115,18 T155,12 L180,8 L180,36 L0,36 Z" fill="url(#spark2)"/>
                <path d="M0,28 Q28,31 58,20 T115,18 T155,12 L180,8" fill="none" stroke="#2C7769" stroke-width="2.2" stroke-linecap="round"/>
            </svg>
            <div class="d-flex justify-content-between align-items-center pt-1" style="font-size: 0.72rem;">
                <span style="color: var(--qc-sage-text);">{{ number_format($postsWithPhoto) }} foto &bull; {{ number_format($totalStories) }} stories</span>
                <a href="{{ route('posts.index') }}" class="text-decoration-none fw-semibold" style="color: var(--qc-teal);">Kelola <i class="bi bi-arrow-right"></i></a>
            </div>
        </div>
    </div>

    <div class="col qc-animate qc-delay-3">
        <div class="qc-kpi-card d-flex flex-column justify-content-between">
            <div class="d-flex justify-content-between align-items-start mb-2">
                <div>
                    <div class="small fw-semibold text-uppercase" style="color: var(--qc-sage-text); font-size: 0.69rem; letter-spacing: 0.04em;">Interaksi Sosial</div>
                    <div class="qc-kpi-value mt-1 qc-counter" data-target="{{ $totalInteraksi }}">{{ number_format($totalInteraksi) }}</div>
                </div>
                <div class="stat-icon" style="background-color: #FCE9EA; color: #C94A56;">
                    <i class="bi bi-heart-fill"></i>
                </div>
            </div>
            <svg class="qc-sparkline my-1" viewBox="0 0 180 36" preserveAspectRatio="none">
                <defs>
                    <linearGradient id="spark3" x1="0" y1="0" x2="0" y2="1">
                        <stop offset="0%" stop-color="#82A86C" stop-opacity="0.32"/>
                        <stop offset="100%" stop-color="#82A86C" stop-opacity="0"/>
                    </linearGradient>
                </defs>
                <path d="M0,32 Q35,28 65,18 T120,14 T158,10 L180,5 L180,36 L0,36 Z" fill="url(#spark3)"/>
                <path d="M0,32 Q35,28 65,18 T120,14 T158,10 L180,5" fill="none" stroke="#82A86C" stroke-width="2.2" stroke-linecap="round"/>
            </svg>
            <div class="d-flex justify-content-between align-items-center pt-1" style="font-size: 0.72rem;">
                <span style="color: var(--qc-sage-text);">{{ number_format($totalLikes) }} Like &bull; {{ number_format($totalComments) }} Komen</span>
                <a href="{{ route('posts.index') }}" class="text-decoration-none fw-semibold" style="color: var(--qc-primary);">Lihat <i class="bi bi-arrow-right"></i></a>
            </div>
        </div>
    </div>

    <div class="col qc-animate qc-delay-4">
        <div class="qc-kpi-card d-flex flex-column justify-content-between">
            <div class="d-flex justify-content-between align-items-start mb-2">
                <div>
                    <div class="small fw-semibold text-uppercase" style="color: var(--qc-sage-text); font-size: 0.69rem; letter-spacing: 0.04em;">Laporan / Moderasi</div>
                    <div class="qc-kpi-value mt-1 qc-counter" data-target="{{ $pendingReports }}">{{ number_format($pendingReports) }}</div>
                </div>
                <div class="stat-icon" style="background-color: #FDF3DC; color: #B47814;">
                    <i class="bi bi-exclamation-triangle-fill"></i>
                </div>
            </div>
            <svg class="qc-sparkline my-1" viewBox="0 0 180 36" preserveAspectRatio="none">
                <defs>
                    <linearGradient id="spark4" x1="0" y1="0" x2="0" y2="1">
                        <stop offset="0%" stop-color="#D97706" stop-opacity="0.25"/>
                        <stop offset="100%" stop-color="#D97706" stop-opacity="0"/>
                    </linearGradient>
                </defs>
                <path d="M0,26 Q35,20 70,27 T125,19 T160,22 L180,14 L180,36 L0,36 Z" fill="url(#spark4)"/>
                <path d="M0,26 Q35,20 70,27 T125,19 T160,22 L180,14" fill="none" stroke="#D97706" stroke-width="2.2" stroke-linecap="round"/>
            </svg>
            <div class="d-flex justify-content-between align-items-center pt-1" style="font-size: 0.72rem;">
                <span style="color: var(--qc-sage-text);">{{ number_format($totalReports) }} total &bull; {{ $resolvedSla }}% ditangani</span>
                <a href="{{ route('reports.index') }}" class="text-decoration-none fw-semibold" style="color: #8A6116;">Proses <i class="bi bi-arrow-right"></i></a>
            </div>
        </div>
    </div>

    <div class="col qc-animate qc-delay-5">
        <div class="qc-kpi-card d-flex flex-column justify-content-between">
            <div class="d-flex justify-content-between align-items-start mb-2">
                <div>
                    <div class="small fw-semibold text-uppercase" style="color: var(--qc-sage-text); font-size: 0.69rem; letter-spacing: 0.04em;">Push &amp; Lokasi Peta</div>
                    <div class="qc-kpi-value mt-1 qc-counter" data-target="{{ $postsWithLocation }}">{{ number_format($postsWithLocation) }}</div>
                </div>
                <div class="stat-icon" style="background-color: #E9F5E2; color: #134D39;">
                    <i class="bi bi-broadcast-pin"></i>
                </div>
            </div>
            <svg class="qc-sparkline my-1" viewBox="0 0 180 36" preserveAspectRatio="none">
                <defs>
                    <linearGradient id="spark5" x1="0" y1="0" x2="0" y2="1">
                        <stop offset="0%" stop-color="#134D39" stop-opacity="0.25"/>
                        <stop offset="100%" stop-color="#134D39" stop-opacity="0"/>
                    </linearGradient>
                </defs>
                <path d="M0,29 Q40,26 75,22 T130,15 T162,12 L180,7 L180,36 L0,36 Z" fill="url(#spark5)"/>
                <path d="M0,29 Q40,26 75,22 T130,15 T162,12 L180,7" fill="none" stroke="#134D39" stroke-width="2.2" stroke-linecap="round"/>
            </svg>
            <div class="d-flex justify-content-between align-items-center pt-1" style="font-size: 0.72rem;">
                <span style="color: var(--qc-sage-text);">{{ number_format($totalBroadcasts) }} broadcast</span>
                <a href="{{ route('notifications.index') }}" class="text-decoration-none fw-semibold" style="color: var(--qc-primary);">Riwayat <i class="bi bi-arrow-right"></i></a>
            </div>
        </div>
    </div>
</div>

<!-- Row 2: Grafik Tren Aktivitas + Distribusi & Hashtag/Lokasi Terpopuler -->
<div class="row g-4 mb-4" id="analytics-section">
    <div class="col-xl-8 qc-animate qc-delay-2">
        <div class="card table-card h-100">
            <div class="card-header bg-transparent py-3 px-4 d-flex flex-wrap justify-content-between align-items-center gap-2" style="border-color: var(--qc-border) !important;">
                <div>
                    <h2 class="h6 fw-bold mb-0" style="color: var(--qc-dark);">
                        <i class="bi bi-activity me-2" style="color: var(--qc-primary);"></i>Tren Aktivitas Pengguna &amp; Konten Mobile
                    </h2>
                    <small style="color: var(--qc-sage-text);">Perbandingan pengguna baru, unggahan postingan, dan interaksi/laporan di database</small>
                </div>
                <div class="d-flex align-items-center gap-2 flex-wrap">
                    <span class="qc-peak-pill" id="qcTrendPeakPill">
                        <i class="bi bi-stars" style="color: var(--qc-primary);"></i>
                        <span>Puncak: {{ $trendData['7d']['peak'] }} ({{ $trendData['7d']['peakLabel'] }})</span>
                    </span>
                    <div class="d-flex gap-1" role="group" aria-label="Rentang waktu grafik">
                        <button type="button" class="qc-range-btn active" data-range="7d">7 Hari</button>
                        <button type="button" class="qc-range-btn" data-range="30d">30 Hari</button>
                        <button type="button" class="qc-range-btn" data-range="all">Semua</button>
                    </div>
                </div>
            </div>
            <div class="card-body p-4">
                <div style="height: 270px; position: relative;">
                    <canvas id="qcTrendChart"></canvas>
                </div>
            </div>
        </div>
    </div>

    <div class="col-xl-4 qc-animate qc-delay-3">
        <div class="row g-4 h-100">
            <div class="col-12">
                <div class="card table-card">
                    <div class="card-header bg-transparent py-3 px-4" style="border-color: var(--qc-border) !important;">
                        <h2 class="h6 fw-bold mb-0" style="color: var(--qc-dark);">
                            <i class="bi bi-pie-chart-fill me-2" style="color: var(--qc-teal);"></i>Distribusi Aktivitas Qcumber
                        </h2>
                    </div>
                    <div class="card-body p-3 px-4">
                        <div class="row align-items-center g-2">
                            <div class="col-5">
                                <div style="height: 140px; position: relative;">
                                    <canvas id="qcDistributionChart"></canvas>
                                </div>
                            </div>
                            <div class="col-7">
                                <div class="d-flex flex-column gap-2" style="font-size: 0.78rem;">
                                    @php
                                        $dotColors = ['#165540', '#2C7769', '#82A86C', '#C7E39F', '#D97706'];
                                    @endphp
                                    @foreach ($distribution as $idx => $dist)
                                        <div class="d-flex justify-content-between align-items-center">
                                            <span class="d-inline-flex align-items-center gap-2" style="color: var(--qc-dark);">
                                                <span class="rounded-circle d-inline-block" style="width: 9px; height: 9px; background-color: {{ $dotColors[$idx] ?? '#165540' }};"></span>
                                                {{ $dist['label'] }}
                                            </span>
                                            <span class="fw-semibold" style="color: var(--qc-sage-text);">
                                                {{ number_format($dist['value']) }} <small>({{ $dist['percent'] }}%)</small>
                                            </span>
                                        </div>
                                    @endforeach
                                </div>
                            </div>
                        </div>
                    </div>
                </div>
            </div>

            <div class="col-12">
                <div class="card table-card h-100">
                    <div class="card-header bg-transparent py-3 px-4 d-flex justify-content-between align-items-center" style="border-color: var(--qc-border) !important;">
                        <h2 class="h6 fw-bold mb-0" style="color: var(--qc-dark);">
                            <i class="bi bi-hash me-1" style="color: var(--qc-cucumber);"></i>Hashtag &amp; Lokasi Populer
                        </h2>
                        <a href="{{ route('posts.index') }}" class="small text-decoration-none fw-semibold" style="color: var(--qc-primary);">Postingan</a>
                    </div>
                    <div class="card-body p-3 px-4">
                        <div class="small fw-semibold mb-2" style="color: var(--qc-sage-text); font-size: 0.72rem;">HASHTAG DARI CAPTION</div>
                        <div class="d-flex flex-wrap gap-2 mb-3">
                            @forelse ($topHashtags as $tag)
                                <a href="{{ route('posts.index', ['q' => $tag['label']]) }}" class="qc-chip">
                                    {{ $tag['label'] }} <span class="ms-1 opacity-75">({{ $tag['count'] }})</span>
                                </a>
                            @empty
                                <span class="small" style="color: var(--qc-sage-text);">Belum ada #hashtag pada postingan.</span>
                            @endforelse
                        </div>

                        <div class="small fw-semibold mb-2" style="color: var(--qc-sage-text); font-size: 0.72rem;">LOKASI TERPOPULER</div>
                        <div class="d-flex flex-wrap gap-2">
                            @forelse ($topLocations as $loc)
                                <a href="{{ route('posts.index', ['q' => $loc['label']]) }}" class="qc-chip">
                                    <i class="bi bi-geo-alt-fill me-1"></i>{{ $loc['label'] }} ({{ $loc['count'] }})
                                </a>
                            @empty
                                <span class="small" style="color: var(--qc-sage-text);">Belum ada tag lokasi pada postingan.</span>
                            @endforelse
                        </div>
                    </div>
                </div>
            </div>
        </div>
    </div>
</div>

<!-- Row 3: Antrean Moderasi Konten Live + Status Kesehatan & Broadcast Cepat -->
<div class="row g-4">
    <div class="col-xl-8 qc-animate qc-delay-4">
        <div class="card table-card h-100">
            <div class="card-header bg-transparent py-3 px-4 d-flex flex-wrap justify-content-between align-items-center gap-2" style="border-color: var(--qc-border) !important;">
                <div>
                    <h2 class="h6 fw-bold mb-0" style="color: var(--qc-dark);">
                        <i class="bi bi-shield-check me-2" style="color: var(--qc-primary);"></i>Antrean Moderasi Konten Live (Media Sosial)
                    </h2>
                    <small style="color: var(--qc-sage-text);">Kelola laporan masalah pengguna dan tindak lanjuti secara langsung</small>
                </div>
                <a href="{{ route('reports.index') }}" class="btn btn-sm btn-qc-soft px-3">
                    Lihat Semua Laporan <i class="bi bi-arrow-right ms-1"></i>
                </a>
            </div>

            <div class="table-responsive">
                <table class="table table-hover align-middle mb-0 qc-table-animate">
                    <thead>
                        <tr>
                            <th class="ps-4">ID</th>
                            <th>Pengguna / Pelapor</th>
                            <th>Kategori</th>
                            <th>Alasan Laporan</th>
                            <th>Status</th>
                            <th class="pe-4">Aksi Cepat</th>
                        </tr>
                    </thead>
                    <tbody>
                        @forelse ($moderationQueue as $item)
                            <tr>
                                <td class="ps-4 fw-semibold" style="color: var(--qc-primary);">{{ $item['code'] }}</td>
                                <td>
                                    <div class="d-flex align-items-center gap-2">
                                        <span class="rounded-circle d-inline-flex align-items-center justify-content-center fw-bold flex-shrink-0" style="width: 32px; height: 32px; background-color: var(--qc-tint); color: var(--qc-dark); font-size: 0.78rem; overflow: hidden;">
                                            @if (!empty($item['reporter_photo']))
                                                <img src="{{ $item['reporter_photo'] }}" alt="" style="width: 100%; height: 100%; object-fit: cover;">
                                            @else
                                                {{ $item['reporter_initial'] }}
                                            @endif
                                        </span>
                                        <div class="lh-sm">
                                            <div class="fw-semibold small" style="color: var(--qc-dark);">{{ $item['reporter_name'] }}</div>
                                            <small style="color: var(--qc-sage-text); font-size: 0.72rem;">{{ $item['reporter_handle'] }} &bull; {{ $item['created_at_relative'] }}</small>
                                        </div>
                                    </div>
                                </td>
                                <td><span class="qc-chip">{{ $item['category'] }}</span></td>
                                <td style="max-width: 220px;">
                                    <span class="small d-inline-block text-truncate" style="max-width: 210px; color: var(--qc-dark);" title="{{ $item['description'] }}">
                                        {{ $item['description'] }}
                                    </span>
                                </td>
                                <td>
                                    <span class="{{ $item['risk_class'] }}">{{ $item['risk_label'] }}</span>
                                </td>
                                <td class="pe-4 text-nowrap">
                                    <div class="d-flex gap-1">
                                        @if ($item['status'] === 'Pending')
                                            <form method="POST" action="{{ route('reports.updateStatus', $item['id']) }}" class="d-inline">
                                                @csrf
                                                <input type="hidden" name="status" value="Diproses">
                                                <button type="submit" class="btn btn-sm btn-qc-soft py-1 px-2" style="font-size: 0.72rem;">Proses</button>
                                            </form>
                                        @endif
                                        @if ($item['status'] !== 'Selesai')
                                            <form method="POST" action="{{ route('reports.updateStatus', $item['id']) }}" class="d-inline">
                                                @csrf
                                                <input type="hidden" name="status" value="Selesai">
                                                <button type="submit" class="btn btn-sm btn-qc py-1 px-2" style="font-size: 0.72rem;">Selesai</button>
                                            </form>
                                        @else
                                            <a href="{{ route('reports.index') }}" class="btn btn-sm btn-outline-secondary py-1 px-2" style="font-size: 0.72rem;">Detail</a>
                                        @endif
                                    </div>
                                </td>
                            </tr>
                        @empty
                            <tr>
                                <td colspan="6" class="text-center py-5" style="color: var(--qc-sage-text);">
                                    <i class="bi bi-check2-circle fs-3 d-block mb-1 text-success"></i>
                                    Belum ada antrean laporan moderasi saat ini.
                                </td>
                            </tr>
                        @endforelse
                    </tbody>
                </table>
            </div>
        </div>
    </div>

    <div class="col-xl-4 qc-animate qc-delay-5">
        <div class="card table-card h-100">
            <div class="card-header bg-transparent py-3 px-4" style="border-color: var(--qc-border) !important;">
                <h2 class="h6 fw-bold mb-0" style="color: var(--qc-dark);">
                    <i class="bi bi-cpu-fill me-2" style="color: var(--qc-teal);"></i>Status Aplikasi &amp; Broadcast Cepat
                </h2>
            </div>
            <div class="card-body p-4 d-flex flex-column justify-content-between gap-3">
                <div class="d-flex flex-column gap-2">
                    <div class="qc-health-row d-flex justify-content-between align-items-center">
                        <div class="d-flex align-items-center gap-2">
                            <span class="rounded-3 d-inline-flex align-items-center justify-content-center" style="width: 32px; height: 32px; background: var(--qc-tint); color: var(--qc-primary);">
                                <i class="bi bi-android2"></i>
                            </span>
                            <div class="lh-sm">
                                <div class="fw-semibold small" style="color: var(--qc-dark);">Aplikasi Mobile Qcumber</div>
                                <small style="color: var(--qc-sage-text); font-size: 0.7rem;">{{ number_format($usersWithFcm) }} perangkat terdaftar FCM</small>
                            </div>
                        </div>
                        <span class="qc-badge-low">AKTIF</span>
                    </div>

                    <div class="qc-health-row d-flex justify-content-between align-items-center">
                        <div class="d-flex align-items-center gap-2">
                            <span class="rounded-3 d-inline-flex align-items-center justify-content-center" style="width: 32px; height: 32px; background: var(--qc-tint); color: var(--qc-teal);">
                                <i class="bi bi-database-check"></i>
                            </span>
                            <div class="lh-sm">
                                <div class="fw-semibold small" style="color: var(--qc-dark);">MySQL (db_qcumber)</div>
                                <small style="color: var(--qc-sage-text); font-size: 0.7rem;">Latency: {{ $dbLatencyMs }}ms &bull; v{{ $mysqlVersion }}</small>
                            </div>
                        </div>
                        <a href="{{ route('admin.system') }}" class="text-decoration-none small fw-semibold" style="color: var(--qc-primary);">Cek <i class="bi bi-chevron-right"></i></a>
                    </div>
                </div>

                <div class="pt-2 border-top" style="border-color: var(--qc-border) !important;">
                    <div class="fw-semibold small mb-2" style="color: var(--qc-dark);">
                        <i class="bi bi-megaphone-fill me-1" style="color: var(--qc-primary);"></i>Form Cepat Broadcast Push
                    </div>
                    <form method="POST" action="{{ route('notifications.broadcast') }}" class="d-flex flex-column gap-2">
                        @csrf
                        <input type="hidden" name="redirect_to" value="dashboard">
                        <input type="hidden" name="target_uid" value="all">
                        <input
                            type="text"
                            name="title"
                            class="form-control form-control-sm rounded-3"
                            placeholder="Judul notifikasi..."
                            style="border-color: var(--qc-border);"
                            required
                        >
                        <textarea
                            name="body"
                            rows="2"
                            class="form-control form-control-sm rounded-3"
                            placeholder="Isi pesan singkat untuk semua user..."
                            style="border-color: var(--qc-border);"
                            required
                        ></textarea>
                        <button type="submit" class="btn btn-sm btn-qc w-100 py-2">
                            <i class="bi bi-send-fill me-1"></i>Kirim Sekarang (Semua User)
                        </button>
                    </form>
                    @if (!empty($recentBroadcasts))
                        <div class="mt-2 small" style="color: var(--qc-sage-text); font-size: 0.7rem;">
                            Terakhir: <strong>{{ $recentBroadcasts[0]['title'] }}</strong> ({{ $recentBroadcasts[0]['sent_at'] }})
                        </div>
                    @endif
                </div>
            </div>
        </div>
    </div>
</div>
@endsection

@push('scripts')
<script src="https://cdn.jsdelivr.net/npm/chart.js@4.4.4/dist/chart.umd.min.js"></script>
<script>
document.addEventListener('DOMContentLoaded', function () {
    if (typeof Chart === 'undefined') {
        return;
    }

    const trendMap = @json($trendData);
    const distData = @json($distribution);

    const trendCanvas = document.getElementById('qcTrendChart');
    const peakPill = document.getElementById('qcTrendPeakPill');
    let trendChart = null;

    if (trendCanvas) {
        const ctx = trendCanvas.getContext('2d');
        const gradPrimary = ctx.createLinearGradient(0, 0, 0, 260);
        gradPrimary.addColorStop(0, 'rgba(22, 85, 64, 0.28)');
        gradPrimary.addColorStop(1, 'rgba(22, 85, 64, 0.0)');

        const gradTeal = ctx.createLinearGradient(0, 0, 0, 260);
        gradTeal.addColorStop(0, 'rgba(44, 119, 105, 0.22)');
        gradTeal.addColorStop(1, 'rgba(44, 119, 105, 0.0)');

        function buildChartConfig(rangeKey) {
            const d = trendMap[rangeKey] || trendMap['7d'];
            return {
                labels: d.labels,
                datasets: [
                    {
                        label: 'Pengguna Baru',
                        data: d.users,
                        borderColor: '#165540',
                        backgroundColor: gradPrimary,
                        borderWidth: 2.5,
                        tension: 0.38,
                        fill: true,
                        pointRadius: 3,
                        pointBackgroundColor: '#165540'
                    },
                    {
                        label: 'Postingan',
                        data: d.posts,
                        borderColor: '#2C7769',
                        backgroundColor: gradTeal,
                        borderWidth: 2.5,
                        tension: 0.38,
                        fill: true,
                        pointRadius: 3,
                        pointBackgroundColor: '#2C7769'
                    },
                    {
                        label: 'Komentar & Laporan',
                        data: d.interactions,
                        borderColor: '#82A86C',
                        backgroundColor: 'transparent',
                        borderWidth: 2,
                        borderDash: [5, 4],
                        tension: 0.38,
                        fill: false,
                        pointRadius: 2.5,
                        pointBackgroundColor: '#82A86C'
                    }
                ]
            };
        }

        trendChart = new Chart(ctx, {
            type: 'line',
            data: buildChartConfig('7d'),
            options: {
                responsive: true,
                maintainAspectRatio: false,
                interaction: { mode: 'index', intersect: false },
                plugins: {
                    legend: {
                        position: 'bottom',
                        labels: { usePointStyle: true, boxWidth: 8, color: '#134D39', font: { family: 'Poppins', size: 11 } }
                    }
                },
                scales: {
                    x: {
                        grid: { display: false },
                        ticks: { color: '#536947', font: { family: 'Poppins', size: 11 } }
                    },
                    y: {
                        beginAtZero: true,
                        ticks: { precision: 0, color: '#536947', font: { family: 'Poppins', size: 11 } },
                        grid: { color: 'rgba(174, 208, 155, 0.25)' }
                    }
                }
            }
        });

        document.querySelectorAll('.qc-range-btn[data-range]').forEach(function (btn) {
            btn.addEventListener('click', function () {
                const range = btn.getAttribute('data-range');
                document.querySelectorAll('.qc-range-btn[data-range]').forEach(b => b.classList.remove('active'));
                btn.classList.add('active');

                const next = buildChartConfig(range);
                trendChart.data.labels = next.labels;
                trendChart.data.datasets[0].data = next.datasets[0].data;
                trendChart.data.datasets[1].data = next.datasets[1].data;
                trendChart.data.datasets[2].data = next.datasets[2].data;
                trendChart.update();

                const d = trendMap[range] || trendMap['7d'];
                if (peakPill) {
                    peakPill.innerHTML = '<i class="bi bi-stars" style="color: var(--qc-primary);"></i><span>Puncak: ' + d.peak + ' (' + d.peakLabel + ')</span>';
                }
            });
        });
    }

    const distCanvas = document.getElementById('qcDistributionChart');
    if (distCanvas) {
        const values = distData.map(item => item.value);
        const hasValues = values.some(v => v > 0);
        new Chart(distCanvas.getContext('2d'), {
            type: 'doughnut',
            data: {
                labels: distData.map(item => item.label),
                datasets: [{
                    data: hasValues ? values : [1, 1, 1, 1, 1],
                    backgroundColor: ['#165540', '#2C7769', '#82A86C', '#C7E39F', '#D97706'],
                    borderWidth: 2,
                    borderColor: '#FFFFFF'
                }]
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                cutout: '66%',
                plugins: {
                    legend: { display: false }
                }
            }
        });
    }
});
</script>
@endpush
