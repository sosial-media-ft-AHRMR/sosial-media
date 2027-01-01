@extends('layouts.admin')

@section('content')
@if (session('flash_success'))
    <div class="alert alert-success alert-dismissible fade show shadow-sm rounded-4 qc-animate" role="alert">
        <i class="bi bi-check-circle me-1"></i>{{ session('flash_success') }}
        <button type="button" class="btn-close" data-bs-dismiss="alert" aria-label="Close"></button>
    </div>
@endif

@if (session('flash_error'))
    <div class="alert alert-danger alert-dismissible fade show shadow-sm rounded-4 qc-animate" role="alert">
        <i class="bi bi-exclamation-circle me-1"></i>{{ session('flash_error') }}
        <button type="button" class="btn-close" data-bs-dismiss="alert" aria-label="Close"></button>
    </div>
@endif

@if ($queryError)
    <div class="alert alert-warning shadow-sm rounded-4 qc-animate" role="alert">
        <i class="bi bi-exclamation-circle me-1"></i>{{ $queryError }}
    </div>
@endif

<div class="card table-card qc-animate qc-table-animate">
    <div class="card-header bg-transparent py-3 px-4 d-flex flex-wrap justify-content-between align-items-center gap-3" style="border-color: var(--qc-border) !important;">
        <div>
            <h2 class="h6 fw-bold mb-0" style="color: var(--qc-dark);">Daftar Laporan Masalah</h2>
            <small style="color: var(--qc-sage-text);">Total ditampilkan: <strong>{{ count($reports) }}</strong> laporan</small>
        </div>

        <div class="btn-group btn-group-sm" role="group" aria-label="Filter status laporan">
            <a href="{{ route('reports.index') }}" class="btn {{ $statusFilter === '' ? 'btn-qc' : 'btn-outline-secondary' }}">Semua</a>
            @foreach ($allowedStatuses as $st)
                <a
                    href="{{ route('reports.index', ['status' => $st]) }}"
                    class="btn {{ $statusFilter === $st ? 'btn-qc' : 'btn-outline-secondary' }}"
                >
                    {{ $st }}
                </a>
            @endforeach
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
                @if (empty($reports))
                    <tr>
                        <td colspan="5" class="text-center py-5" style="color: var(--qc-sage-text);">
                            <i class="bi bi-flag fs-3 d-block mb-2"></i>
                            Belum ada laporan masalah yang masuk.
                        </td>
                    </tr>
                @else
                    @foreach ($reports as $index => $report)
                        <tr>
                            <td class="ps-4">{{ $index + 1 }}</td>
                            <td>
                                <span class="qc-chip">{{ $report['category'] }}</span>
                            </td>
                            <td style="max-width: 420px;">
                                <div class="fw-medium" style="color: var(--qc-dark);">{{ $report['description'] }}</div>
                                <small style="color: var(--qc-sage-text);">
                                    @if ($report['reporter_name'] !== '')
                                        Pelapor: {{ $report['reporter_name'] }}
                                        @if ($report['reporter_handle'] !== '')
                                            ({{ $report['reporter_handle'] }})
                                        @endif
                                        &bull;
                                    @elseif ($report['user_uid'] !== '')
                                        UID: {{ $report['user_uid'] }} &bull;
                                    @endif
                                    {{ $report['created_at_formatted'] }}
                                </small>
                            </td>
                            <td>
                                <span class="badge rounded-pill px-3 py-2 {{ $report['badge_class'] }}">
                                    {{ $report['status'] }}
                                </span>
                            </td>
                            <td class="pe-4">
                                <form method="POST" action="{{ route('reports.updateStatus', ['id' => $report['id']]) }}" class="d-flex align-items-center gap-2">
                                    @csrf
                                    <input type="hidden" name="current_filter" value="{{ $statusFilter }}">

                                    <select name="status" class="form-select form-select-sm rounded-3" style="width: 130px; border-color: var(--qc-border);">
                                        @foreach ($allowedStatuses as $st)
                                            <option value="{{ $st }}" {{ $report['status'] === $st ? 'selected' : '' }}>
                                                {{ $st }}
                                            </option>
                                        @endforeach
                                    </select>
                                    <button type="submit" class="btn btn-sm btn-qc text-nowrap px-3">
                                        Ubah Status
                                    </button>
                                </form>
                            </td>
                        </tr>
                    @endforeach
                @endif
            </tbody>
        </table>
    </div>
</div>
@endsection
