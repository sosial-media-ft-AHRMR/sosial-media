@extends('layouts.admin')

@section('content')
@if ($queryError)
    <div class="alert alert-warning shadow-sm rounded-4 qc-animate" role="alert">
        <i class="bi bi-exclamation-circle me-1"></i>{{ $queryError }}
    </div>
@endif

<div class="card table-card mb-4 qc-animate">
    <div class="card-body p-4 d-flex flex-wrap justify-content-between align-items-center gap-3">
        <div>
            <h2 class="h6 fw-bold mb-1" style="color: var(--qc-dark);">Hasil Pencarian Global: "{{ $q }}"</h2>
            <small style="color: var(--qc-sage-text);">
                Ditemukan <strong>{{ count($users) }}</strong> pengguna,
                <strong>{{ count($posts) }}</strong> postingan, dan
                <strong>{{ count($reports) }}</strong> laporan.
            </small>
        </div>
        <form method="GET" action="{{ route('admin.search') }}" class="d-flex gap-2">
            <input type="text" name="q" value="{{ $q }}" class="form-control form-control-sm rounded-3" placeholder="Cari kata kunci..." style="min-width: 240px;">
            <button type="submit" class="btn btn-sm btn-qc px-3"><i class="bi bi-search"></i> Cari</button>
        </form>
    </div>
</div>

<div class="row g-4">
    <div class="col-lg-6 qc-animate qc-delay-1">
        <div class="card table-card h-100">
            <div class="card-header bg-transparent py-3 px-4" style="border-color: var(--qc-border) !important;">
                <h3 class="h6 fw-bold mb-0" style="color: var(--qc-dark);"><i class="bi bi-people-fill me-2" style="color: var(--qc-primary);"></i>Pengguna ({{ count($users) }})</h3>
            </div>
            <div class="list-group list-group-flush">
                @forelse ($users as $u)
                    <a href="{{ route('users.index', ['q' => $u->username ?: $u->name]) }}" class="list-group-item list-group-item-action px-4 py-3 d-flex justify-content-between align-items-center">
                        <div>
                            <div class="fw-semibold" style="color: var(--qc-dark);">{{ $u->name }}</div>
                            <small style="color: var(--qc-teal);">{{ '@' . ltrim((string) $u->username, '@') }}</small> &bull;
                            <small style="color: var(--qc-sage-text);">{{ $u->email }}</small>
                        </div>
                        <i class="bi bi-arrow-right text-muted"></i>
                    </a>
                @empty
                    <div class="p-4 text-center small" style="color: var(--qc-sage-text);">Tidak ada pengguna yang cocok.</div>
                @endforelse
            </div>
        </div>
    </div>

    <div class="col-lg-6 qc-animate qc-delay-2">
        <div class="card table-card h-100">
            <div class="card-header bg-transparent py-3 px-4" style="border-color: var(--qc-border) !important;">
                <h3 class="h6 fw-bold mb-0" style="color: var(--qc-dark);"><i class="bi bi-flag-fill me-2" style="color: #B47814;"></i>Laporan ({{ count($reports) }})</h3>
            </div>
            <div class="list-group list-group-flush">
                @forelse ($reports as $r)
                    <a href="{{ route('reports.index') }}" class="list-group-item list-group-item-action px-4 py-3">
                        <div class="d-flex justify-content-between">
                            <span class="qc-chip">{{ $r->category ?: 'Umum' }}</span>
                            <span class="small fw-semibold" style="color: var(--qc-primary);">{{ $r->status }}</span>
                        </div>
                        <div class="small mt-1" style="color: var(--qc-dark);">{{ $r->description }}</div>
                    </a>
                @empty
                    <div class="p-4 text-center small" style="color: var(--qc-sage-text);">Tidak ada laporan yang cocok.</div>
                @endforelse
            </div>
        </div>
    </div>

    <div class="col-12 qc-animate qc-delay-3">
        <div class="card table-card">
            <div class="card-header bg-transparent py-3 px-4" style="border-color: var(--qc-border) !important;">
                <h3 class="h6 fw-bold mb-0" style="color: var(--qc-dark);"><i class="bi bi-images me-2" style="color: var(--qc-teal);"></i>Postingan ({{ count($posts) }})</h3>
            </div>
            <div class="list-group list-group-flush">
                @forelse ($posts as $p)
                    <a href="{{ route('posts.index', ['q' => $q]) }}" class="list-group-item list-group-item-action px-4 py-3 d-flex align-items-center gap-3">
                        @if (!empty($p->resolved_image))
                            <img src="{{ $p->resolved_image }}" alt="Post" class="rounded-3 border" style="width: 52px; height: 52px; object-fit: cover;">
                        @endif
                        <div class="flex-grow-1">
                            <div class="fw-semibold" style="color: var(--qc-dark);">{{ $p->author_name }} <small style="color: var(--qc-teal);">{{ $p->author_username ? '@' . ltrim((string) $p->author_username, '@') : '' }}</small></div>
                            <div class="small" style="color: var(--qc-sage-text);">{{ $p->caption ?: '-' }}</div>
                        </div>
                        @if (!empty($p->location_name))
                            <span class="qc-chip"><i class="bi bi-geo-alt-fill me-1"></i>{{ $p->location_name }}</span>
                        @endif
                    </a>
                @empty
                    <div class="p-4 text-center small" style="color: var(--qc-sage-text);">Tidak ada postingan yang cocok.</div>
                @endforelse
            </div>
        </div>
    </div>
</div>
@endsection
