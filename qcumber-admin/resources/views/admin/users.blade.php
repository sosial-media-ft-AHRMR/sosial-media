@extends('layouts.admin')

@section('content')
@if ($queryError)
    <div class="alert alert-warning shadow-sm rounded-4 qc-animate" role="alert">
        <i class="bi bi-exclamation-circle me-1"></i>{{ $queryError }}
    </div>
@endif

<div class="card table-card qc-animate qc-table-animate">
    <div class="card-header bg-transparent py-3 px-4 d-flex flex-wrap justify-content-between align-items-center gap-3" style="border-color: var(--qc-border) !important;">
        <div>
            <h2 class="h6 fw-bold mb-0" style="color: var(--qc-dark);">Daftar Pengguna Terdaftar</h2>
            <small style="color: var(--qc-sage-text);">Total ditampilkan: <strong>{{ count($users) }}</strong> pengguna</small>
        </div>

        <div class="d-flex flex-wrap align-items-center gap-2">
            <a href="{{ route('users.index') }}" class="btn btn-sm {{ empty($onlyFcm) ? 'btn-qc' : 'btn-qc-soft' }} rounded-pill px-3">Semua User</a>
            <a href="{{ route('users.index', ['fcm' => 1]) }}" class="btn btn-sm {{ !empty($onlyFcm) ? 'btn-qc' : 'btn-qc-soft' }} rounded-pill px-3">
                <i class="bi bi-phone-vibrate me-1"></i>FCM Siap
            </a>

            <form method="GET" action="{{ route('users.index') }}" class="d-flex gap-2">
                @if (!empty($onlyFcm))
                    <input type="hidden" name="fcm" value="1">
                @endif
                <input
                    type="text"
                    name="q"
                    value="{{ $search }}"
                    class="form-control form-control-sm rounded-3"
                    placeholder="Cari UID, nama, username, email..."
                    style="min-width: 230px; border-color: var(--qc-border);"
                >
                <button type="submit" class="btn btn-sm btn-qc px-3">
                    <i class="bi bi-search"></i>
                </button>
                @if ($search !== '')
                    <a href="{{ route('users.index', !empty($onlyFcm) ? ['fcm' => 1] : []) }}" class="btn btn-sm btn-outline-secondary rounded-3">Reset</a>
                @endif
            </form>
        </div>
    </div>

    <div class="table-responsive">
        <table class="table table-hover align-middle mb-0">
            <thead>
                <tr>
                    <th class="ps-4">No</th>
                    <th>UID</th>
                    <th>Pengguna</th>
                    <th>Username</th>
                    <th>Email</th>
                    <th>Push FCM</th>
                    <th class="pe-4">Tanggal Daftar</th>
                </tr>
            </thead>
            <tbody>
                @if (empty($users))
                    <tr>
                        <td colspan="7" class="text-center py-5" style="color: var(--qc-sage-text);">
                            <i class="bi bi-inbox fs-3 d-block mb-2"></i>
                            Belum ada data pengguna yang sesuai.
                        </td>
                    </tr>
                @else
                    @foreach ($users as $index => $user)
                        <tr>
                            <td class="ps-4">{{ $index + 1 }}</td>
                            <td><span class="qc-chip"><code>{{ $user['uid'] }}</code></span></td>
                            <td>
                                <div class="d-flex align-items-center gap-2">
                                    <span class="rounded-circle d-inline-flex align-items-center justify-content-center fw-bold flex-shrink-0" style="width: 34px; height: 34px; background-color: var(--qc-tint); color: var(--qc-dark); font-size: 0.8rem; overflow: hidden;">
                                        @if (!empty($user['photo_url']))
                                            <img src="{{ $user['photo_url'] }}" alt="" style="width: 100%; height: 100%; object-fit: cover;">
                                        @else
                                            {{ $user['initial'] }}
                                        @endif
                                    </span>
                                    <div class="lh-sm">
                                        <div class="fw-semibold" style="color: var(--qc-dark);">{{ $user['name'] }}</div>
                                        @if (!empty($user['bio']))
                                            <small class="d-inline-block text-truncate" style="max-width: 190px; color: var(--qc-sage-text); font-size: 0.72rem;">{{ $user['bio'] }}</small>
                                        @endif
                                    </div>
                                </div>
                            </td>
                            <td><span class="fw-medium" style="color: var(--qc-teal);">{{ $user['handle'] }}</span></td>
                            <td>{{ $user['email'] }}</td>
                            <td>
                                @if (!empty($user['has_fcm']))
                                    <span class="qc-badge-low"><i class="bi bi-check-circle-fill me-1"></i>FCM Siap</span>
                                @else
                                    <span class="badge rounded-pill text-bg-light border" style="color: var(--qc-sage-text);">Belum Ada</span>
                                @endif
                            </td>
                            <td class="pe-4 text-nowrap" style="color: var(--qc-sage-text);">{{ $user['created_at_formatted'] }}</td>
                        </tr>
                    @endforeach
                @endif
            </tbody>
        </table>
    </div>
</div>
@endsection
