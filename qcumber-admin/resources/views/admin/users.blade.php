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

        <form method="GET" action="{{ route('users.index') }}" class="d-flex gap-2">
            <input
                type="text"
                name="q"
                value="{{ $search }}"
                class="form-control form-control-sm rounded-3"
                placeholder="Cari UID, nama, username, email..."
                style="min-width: 240px; border-color: var(--qc-border);"
            >
            <button type="submit" class="btn btn-sm btn-qc px-3">
                <i class="bi bi-search"></i>
            </button>
            @if ($search !== '')
                <a href="{{ route('users.index') }}" class="btn btn-sm btn-outline-secondary rounded-3">Reset</a>
            @endif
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
                @if (empty($users))
                    <tr>
                        <td colspan="6" class="text-center py-5" style="color: var(--qc-sage-text);">
                            <i class="bi bi-inbox fs-3 d-block mb-2"></i>
                            Belum ada data pengguna yang sesuai.
                        </td>
                    </tr>
                @else
                    @foreach ($users as $index => $user)
                        <tr>
                            <td class="ps-4">{{ $index + 1 }}</td>
                            <td><span class="qc-chip"><code>{{ $user['uid'] }}</code></span></td>
                            <td class="fw-semibold" style="color: var(--qc-dark);">{{ $user['name'] }}</td>
                            <td><span class="fw-medium" style="color: var(--qc-teal);">{{ $user['handle'] }}</span></td>
                            <td>{{ $user['email'] }}</td>
                            <td class="pe-4 text-nowrap" style="color: var(--qc-sage-text);">{{ $user['created_at_formatted'] }}</td>
                        </tr>
                    @endforeach
                @endif
            </tbody>
        </table>
    </div>
</div>
@endsection
