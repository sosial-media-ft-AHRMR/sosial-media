@extends('layouts.admin')

@push('styles')
<style>
    .qc-tab-pill {
        border-radius: 999px !important;
        padding: 0.42rem 0.95rem;
        font-size: 0.84rem;
        font-weight: 500;
        border: 1px solid var(--qc-border);
        background-color: #FFFFFF;
        color: var(--qc-sage-text);
        position: relative;
        transition: all 0.2s ease;
    }
    .qc-tab-pill:hover {
        background-color: var(--qc-soft-surface);
        color: var(--qc-dark);
    }
    .qc-tab-pill.active {
        background: linear-gradient(135deg, var(--qc-tint) 0%, #D9EECA 100%);
        color: var(--qc-dark);
        border-color: var(--qc-cucumber);
        font-weight: 600;
    }
    .qc-tab-dot {
        width: 8px;
        height: 8px;
        border-radius: 50%;
        background-color: #165540;
        position: absolute;
        top: -2px;
        right: 2px;
        border: 2px solid #FFFFFF;
    }
    .qc-notif-section-header {
        background-color: #F7FBF4;
        color: var(--qc-sage-text);
        font-size: 0.74rem;
        font-weight: 700;
        letter-spacing: 0.05em;
        border-bottom: 1px solid rgba(174, 208, 155, 0.35);
    }
</style>
@endpush

@section('content')
@if (session('flash_success') || session('flash_notif_success'))
    <div class="alert alert-success alert-dismissible fade show shadow-sm rounded-4 qc-animate" role="alert">
        <i class="bi bi-check-circle me-1"></i>{{ session('flash_success') ?? session('flash_notif_success') }}
        <button type="button" class="btn-close" data-bs-dismiss="alert" aria-label="Close"></button>
    </div>
@endif
@if (session('flash_error'))
    <div class="alert alert-danger alert-dismissible fade show shadow-sm rounded-4 qc-animate" role="alert">
        <i class="bi bi-exclamation-triangle me-1"></i>{{ session('flash_error') }}
        <button type="button" class="btn-close" data-bs-dismiss="alert" aria-label="Close"></button>
    </div>
@endif

<div class="row g-4">
    <div class="col-lg-8">
        <div class="card table-card qc-animate">
            <div class="card-header bg-white py-3 px-4 d-flex flex-wrap justify-content-between align-items-center gap-3" style="border-color: var(--qc-border) !important;">
                <div class="d-flex flex-wrap align-items-center gap-2">
                    <a href="{{ route('notifications.index', ['filter' => 'all']) }}" class="btn qc-tab-pill {{ $filter === 'all' ? 'active' : '' }}">
                        Semua ({{ $unreadTotal }} Baru)
                        @if ($unreadTotal > 0)
                            <span class="qc-tab-dot"></span>
                        @endif
                    </a>
                    <a href="{{ route('notifications.index', ['filter' => 'unread']) }}" class="btn qc-tab-pill {{ $filter === 'unread' ? 'active' : '' }}">
                        Belum Dibaca ({{ $unreadTotal }})
                    </a>
                    <a href="{{ route('notifications.index', ['filter' => 'read']) }}" class="btn qc-tab-pill {{ $filter === 'read' ? 'active' : '' }}">
                        Sudah Dibaca ({{ $readTotal }})
                    </a>
                    <a href="{{ route('notifications.index', ['filter' => 'report']) }}" class="btn qc-tab-pill {{ $filter === 'report' ? 'active' : '' }}">
                        Laporan
                    </a>
                </div>

                @if ($unreadTotal > 0)
                    <form method="POST" action="{{ route('notifications.markRead') }}" class="d-inline">
                        @csrf
                        <input type="hidden" name="action" value="mark_all_read">
                        <input type="hidden" name="current_filter" value="{{ $filter }}">
                        <input type="hidden" name="redirect_to" value="notifications">
                        <button type="submit" class="btn btn-sm btn-qc px-3 rounded-pill">
                            <i class="bi bi-check2-all me-1"></i>Tandai Semua Dibaca
                        </button>
                    </form>
                @endif
            </div>

            @if (empty($unreadVisible) && empty($readVisible))
                <div class="text-center py-5" style="color: var(--qc-sage-text);">
                    <i class="bi bi-bell-slash fs-2 d-block mb-2"></i>
                    Tidak ada notifikasi pada tab ini.
                </div>
            @else
                @if (!empty($unreadVisible))
                    <div class="px-4 py-2 qc-notif-section-header">
                        BELUM DIBACA &bull; BARU ({{ count($unreadVisible) }})
                    </div>
                    <div class="list-group list-group-flush">
                        @foreach ($unreadVisible as $idx => $notif)
                            @include('admin.partials.notification_row', ['notif' => $notif, 'idx' => $idx, 'filter' => $filter])
                        @endforeach
                    </div>
                @endif

                @if (!empty($readVisible))
                    <div class="px-4 py-2 qc-notif-section-header {{ !empty($unreadVisible) ? 'border-top' : '' }}" style="border-color: rgba(174, 208, 155, 0.35) !important;">
                        SUDAH DIBACA &bull; SEBELUMNYA ({{ count($readVisible) }})
                    </div>
                    <div class="list-group list-group-flush">
                        @foreach ($readVisible as $idx => $notif)
                            @include('admin.partials.notification_row', ['notif' => $notif, 'idx' => $idx, 'filter' => $filter])
                        @endforeach
                    </div>
                @endif
            @endif
        </div>
    </div>

    <div class="col-lg-4">
        <div class="card table-card qc-animate qc-delay-1 mb-4">
            <div class="card-header bg-transparent py-3 px-4" style="border-color: var(--qc-border) !important;">
                <h2 class="h6 fw-bold mb-0" style="color: var(--qc-dark);">
                    <i class="bi bi-broadcast-pin me-2" style="color: var(--qc-primary);"></i>Kirim Push Broadcast
                </h2>
            </div>
            <div class="card-body p-4">
                <form method="POST" action="{{ route('notifications.broadcast') }}" class="d-flex flex-column gap-3">
                    @csrf
                    <input type="hidden" name="redirect_to" value="notifications">
                    <div>
                        <label class="form-label small fw-semibold" style="color: var(--qc-dark);">Target Pengguna</label>
                        <select name="target_uid" class="form-select form-select-sm rounded-3">
                            <option value="all">Semua Pengguna Terdaftar</option>
                            @foreach ($navBroadcastUsers ?? [] as $bu)
                                <option value="{{ $bu['uid'] }}">
                                    {{ $bu['name'] }} ({{ $bu['handle'] }}){{ $bu['has_token'] ? ' - FCM Siap' : '' }}
                                </option>
                            @endforeach
                        </select>
                    </div>
                    <div>
                        <label class="form-label small fw-semibold" style="color: var(--qc-dark);">Judul</label>
                        <input type="text" name="title" class="form-control form-control-sm rounded-3" placeholder="Judul push notifikasi..." required>
                    </div>
                    <div>
                        <label class="form-label small fw-semibold" style="color: var(--qc-dark);">Pesan</label>
                        <textarea name="body" rows="3" class="form-control form-control-sm rounded-3" placeholder="Tulis pesan untuk aplikasi mobile..." required></textarea>
                    </div>
                    <button type="submit" class="btn btn-sm btn-qc w-100 py-2">
                        <i class="bi bi-send-fill me-1"></i>Kirim Push Broadcast
                    </button>
                </form>
            </div>
        </div>

        <div class="card table-card qc-animate qc-delay-2">
            <div class="card-header bg-transparent py-3 px-4" style="border-color: var(--qc-border) !important;">
                <h2 class="h6 fw-bold mb-0" style="color: var(--qc-dark);">Riwayat Broadcast Terkirim</h2>
            </div>
            <div class="list-group list-group-flush">
                @forelse ($broadcastHistory ?? [] as $bh)
                    <div class="list-group-item px-4 py-3">
                        <div class="d-flex justify-content-between align-items-start gap-2">
                            <div class="fw-semibold small" style="color: var(--qc-dark);">{{ $bh['title'] }}</div>
                            <span class="qc-chip">{{ $bh['target'] }}</span>
                        </div>
                        <div class="small mt-1" style="color: var(--qc-sage-text);">{{ $bh['body'] }}</div>
                        <div class="mt-1" style="font-size: 0.72rem; color: var(--qc-teal);">
                            {{ $bh['status'] }} &bull; {{ $bh['sent_at'] }}
                        </div>
                    </div>
                @empty
                    <div class="p-4 text-center small" style="color: var(--qc-sage-text);">
                        Belum ada riwayat push broadcast.
                    </div>
                @endforelse
            </div>
        </div>
    </div>
</div>
@endsection
