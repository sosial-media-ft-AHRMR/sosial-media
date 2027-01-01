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
            <h2 class="h6 fw-bold mb-0" style="color: var(--qc-dark);">Daftar Cerita (Stories 24 Jam)</h2>
            <small style="color: var(--qc-sage-text);">Total stories aktif/tersimpan: <strong>{{ count($stories) }}</strong></small>
        </div>
        <a href="{{ route('posts.index') }}" class="btn btn-sm btn-qc-soft px-3">
            <i class="bi bi-images me-1"></i>Lihat Postingan Feed
        </a>
    </div>

    <div class="table-responsive">
        <table class="table table-hover align-middle mb-0">
            <thead>
                <tr>
                    <th class="ps-4">No</th>
                    <th>ID</th>
                    <th>Media</th>
                    <th>Pemilik</th>
                    <th>Caption</th>
                    <th>Dibuat</th>
                    <th>Kedaluwarsa</th>
                    <th class="pe-4">Aksi</th>
                </tr>
            </thead>
            <tbody>
                @forelse ($stories as $idx => $story)
                    <tr>
                        <td class="ps-4">{{ $idx + 1 }}</td>
                        <td><span class="qc-chip">#{{ $story['id'] }}</span></td>
                        <td>
                            @if (!empty($story['image_url']))
                                <img src="{{ $story['image_url'] }}" alt="Story" class="rounded-3 border" style="width: 56px; height: 56px; object-fit: cover; border-color: var(--qc-border) !important;">
                            @else
                                <span class="small" style="color: var(--qc-sage-text);">Tanpa media</span>
                            @endif
                        </td>
                        <td>
                            <div class="fw-semibold" style="color: var(--qc-dark);">{{ $story['author_name'] }}</div>
                            <small style="color: var(--qc-teal);">{{ $story['author_handle'] }}</small>
                        </td>
                        <td style="max-width: 260px;">{{ $story['caption'] }}</td>
                        <td class="text-nowrap" style="color: var(--qc-sage-text);">{{ $story['created_at_formatted'] }}</td>
                        <td class="text-nowrap" style="color: var(--qc-sage-text);">{{ $story['expires_at_formatted'] }}</td>
                        <td class="pe-4">
                            <form method="POST" action="{{ route('stories.destroy', $story['id']) }}" onsubmit="return confirm('Hapus story #{{ $story['id'] }}?');">
                                @csrf
                                @method('DELETE')
                                <button type="submit" class="btn btn-sm btn-outline-danger rounded-3">
                                    <i class="bi bi-trash"></i> Hapus
                                </button>
                            </form>
                        </td>
                    </tr>
                @empty
                    <tr>
                        <td colspan="8" class="text-center py-5" style="color: var(--qc-sage-text);">
                            <i class="bi bi-play-circle fs-3 d-block mb-2"></i>
                            Belum ada data stories di database.
                        </td>
                    </tr>
                @endforelse
            </tbody>
        </table>
    </div>
</div>
@endsection
