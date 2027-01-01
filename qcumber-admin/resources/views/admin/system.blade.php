@extends('layouts.admin')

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

@if ($queryError)
    <div class="alert alert-warning shadow-sm rounded-4 qc-animate" role="alert">
        <i class="bi bi-exclamation-circle me-1"></i>{{ $queryError }}
    </div>
@endif

<div class="row g-4 mb-4">
    <div class="col-md-3 qc-animate qc-delay-1">
        <div class="card stat-card h-100 p-4">
            <div class="small fw-semibold text-uppercase mb-1" style="color: var(--qc-sage-text); font-size: 0.72rem;">Database MySQL</div>
            <div class="h5 fw-bold mb-1" style="color: var(--qc-dark);">{{ $dbName }}</div>
            <small style="color: var(--qc-primary);">Versi: {{ $mysqlVersion }} &bull; {{ $dbLatencyMs }}ms</small>
        </div>
    </div>
    <div class="col-md-3 qc-animate qc-delay-2">
        <div class="card stat-card h-100 p-4">
            <div class="small fw-semibold text-uppercase mb-1" style="color: var(--qc-sage-text); font-size: 0.72rem;">Sinkronisasi Firestore</div>
            <div class="h5 fw-bold mb-1" style="color: var(--qc-dark);">{{ $fbSyncConfigured ? ($fbSyncOk ? 'Tersinkron' : 'Terhubung') : 'Belum Aktif' }}</div>
            <small style="color: var(--qc-teal);">{{ $fbSyncNote !== '' ? $fbSyncNote : 'Butuh akun Firebase / Service Account' }}</small>
        </div>
    </div>
    <div class="col-md-3 qc-animate qc-delay-3">
        <div class="card stat-card h-100 p-4">
            <div class="small fw-semibold text-uppercase mb-1" style="color: var(--qc-sage-text); font-size: 0.72rem;">REST API Endpoint</div>
            <div class="h5 fw-bold mb-1" style="color: var(--qc-dark);">qcumber-api</div>
            <small class="{{ $apiExists ? 'text-success' : 'text-danger' }} fw-semibold">
                {{ $apiExists ? 'Direktori Tersedia' : 'Direktori Tidak Ditemukan' }}
            </small>
        </div>
    </div>
    <div class="col-md-3 qc-animate qc-delay-4">
        <div class="card stat-card h-100 p-4">
            <div class="small fw-semibold text-uppercase mb-1" style="color: var(--qc-sage-text); font-size: 0.72rem;">FCM HTTP v1 Gateway</div>
            <div class="h5 fw-bold mb-1" style="color: var(--qc-dark);">{{ $fcmConfigured ? 'Siap Kirim' : 'Mode Siaga' }}</div>
            <small style="color: var(--qc-sage-text);">
                {{ $fcmConfigured ? 'Service Account JSON terdeteksi' : 'Gunakan Service Account JSON untuk FCM langsung' }}
            </small>
        </div>
    </div>
</div>

<div class="row g-4 mb-4">
    <div class="col-lg-6 qc-animate qc-delay-1" id="firebase-connect-box">
        <div class="card table-card h-100">
            <div class="card-header bg-transparent py-3 px-4 d-flex justify-content-between align-items-center" style="border-color: var(--qc-border) !important;">
                <h2 class="h6 fw-bold mb-0" style="color: var(--qc-dark);">
                    <i class="bi bi-cloud-arrow-down-fill me-2" style="color: var(--qc-primary);"></i>Hubungkan Sinkronisasi Cloud Firestore
                </h2>
                <form method="POST" action="{{ route('admin.syncFirebase') }}" class="d-inline">
                    @csrf
                    <input type="hidden" name="redirect_to" value="system">
                    <button type="submit" class="btn btn-sm btn-qc-soft px-3">
                        <i class="bi bi-arrow-repeat me-1"></i>Sinkronkan Sekarang
                    </button>
                </form>
            </div>
            <div class="card-body p-4">
                <p class="small mb-3" style="color: var(--qc-sage-text);">
                    Masukkan email dan kata sandi akun Qcumber Anda (yang terdaftar di Firebase Auth) agar Web Admin otomatis menarik <strong>Users, Postingan, Foto, Like, Komentar, dan Stories</strong> langsung dari aplikasi mobile Anda.
                </p>
                <form method="POST" action="{{ route('admin.connectFirebase') }}" class="d-flex flex-column gap-3">
                    @csrf
                    <div>
                        <label class="form-label small fw-semibold" style="color: var(--qc-dark);">Email Akun Firebase Qcumber</label>
                        <input type="email" name="fb_email" value="{{ $fbSyncEmail ?? '' }}" class="form-control form-control-sm rounded-3" placeholder="contoh: emailanda@gmail.com" required>
                    </div>
                    <div>
                        <label class="form-label small fw-semibold" style="color: var(--qc-dark);">Kata Sandi Akun Qcumber</label>
                        <input type="password" name="fb_password" class="form-control form-control-sm rounded-3" placeholder="Masukkan kata sandi akun Qcumber..." required>
                    </div>
                    <button type="submit" class="btn btn-sm btn-qc py-2">
                        <i class="bi bi-plug-fill me-1"></i>Hubungkan &amp; Sinkronkan Data Sekarang
                    </button>
                </form>
            </div>
        </div>
    </div>

    <div class="col-lg-6 qc-animate qc-delay-2">
        <div class="card table-card qc-table-animate h-100">
            <div class="card-header bg-transparent py-3 px-4" style="border-color: var(--qc-border) !important;">
                <h2 class="h6 fw-bold mb-0" style="color: var(--qc-dark);">Status 6 Tabel Database <code>{{ $dbName }}</code></h2>
            </div>
            <div class="table-responsive">
                <table class="table table-hover align-middle mb-0">
                    <thead>
                        <tr>
                            <th class="ps-4">No</th>
                            <th>Nama Tabel</th>
                            <th>Jumlah Baris</th>
                            <th class="pe-4">Status</th>
                        </tr>
                    </thead>
                    <tbody>
                        @foreach ($tables as $idx => $tbl)
                            <tr>
                                <td class="ps-4">{{ $idx + 1 }}</td>
                                <td><span class="qc-chip"><code>{{ $tbl['name'] }}</code></span></td>
                                <td class="fw-semibold" style="color: var(--qc-dark);">{{ number_format($tbl['rows']) }} data</td>
                                <td class="pe-4">
                                    <span class="{{ $tbl['status'] === 'Aktif' ? 'qc-badge-low' : 'qc-badge-high' }}">
                                        {{ $tbl['status'] }}
                                    </span>
                                </td>
                            </tr>
                        @endforeach
                    </tbody>
                </table>
            </div>
        </div>
    </div>
</div>
@endsection
