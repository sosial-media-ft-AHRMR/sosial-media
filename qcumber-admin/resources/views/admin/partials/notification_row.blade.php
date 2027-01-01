@php
    $isUnread = !empty($notif['is_unread']);
    $openUrl = route('notifications.open', ['open_key' => $notif['key'], 'go' => $notif['route_key']]);
@endphp

<div
    class="list-group-item px-4 py-3 d-flex align-items-center justify-content-between gap-3 qc-notif-row {{ $isUnread ? 'qc-notif-unread' : 'bg-white' }}"
    style="border-color: rgba(174, 208, 155, 0.35); animation-delay: {{ min($idx * 0.04, 0.32) }}s;"
>
    <div class="d-flex align-items-center gap-3 flex-grow-1 min-w-0">
        <span
            class="rounded-circle flex-shrink-0"
            style="width: 9px; height: 9px; background-color: {{ $isUnread ? '#165540' : 'transparent' }};"
            title="{{ $isUnread ? 'Belum dibaca' : 'Sudah dibaca' }}"
        ></span>

        <div class="position-relative flex-shrink-0">
            <div
                class="rounded-circle d-flex align-items-center justify-content-center fw-bold"
                style="width: 48px; height: 48px; background: linear-gradient(135deg, #165540 0%, #82A86C 100%); color: #FFFFFF; overflow: hidden; border: 2px solid rgba(174, 208, 155, 0.7);"
            >
                @if (!empty($notif['actor_avatar']))
                    <img
                        src="{{ $notif['actor_avatar'] }}"
                        alt="{{ $notif['actor_name'] }}"
                        style="width: 100%; height: 100%; object-fit: cover;"
                        onerror="this.style.display='none'; this.nextElementSibling.style.display='inline';"
                    >
                    <span style="display: none;">{{ $notif['actor_initial'] }}</span>
                @else
                    <span>{{ $notif['actor_initial'] }}</span>
                @endif
            </div>
            <span
                class="position-absolute bottom-0 end-0 rounded-circle d-inline-flex align-items-center justify-content-center shadow-sm"
                style="width: 20px; height: 20px; background-color: {{ $notif['icon_bg'] }}; color: {{ $notif['icon_color'] }}; border: 2px solid #FFFFFF; font-size: 0.65rem;"
            >
                <i class="bi {{ $notif['icon'] }}"></i>
            </span>
        </div>

        <a href="{{ $openUrl }}" class="text-decoration-none flex-grow-1 min-w-0">
            <div style="font-size: 0.93rem; color: #1A2B22; line-height: 1.45;">
                <strong style="color: var(--qc-dark);">{{ $notif['actor_handle'] }}</strong>
                {{ $notif['action_text'] }}
                @if (!empty($notif['is_urgent']))
                    <span class="badge rounded-pill text-bg-warning ms-1" style="font-size: 0.68rem;">Pending</span>
                @endif
            </div>
            <div class="d-flex align-items-center gap-2 mt-1" style="font-size: 0.78rem; color: var(--qc-sage-text);">
                <span>{{ $notif['relative_time'] ?? '' }}</span>
                <span>&bull;</span>
                <span>{{ $notif['created_at_formatted'] ?? '-' }}</span>
            </div>
        </a>
    </div>

    <div class="d-flex align-items-center gap-2 flex-shrink-0">
        @if (!empty($notif['post_image']))
            <a href="{{ $openUrl }}" title="Buka postingan terkait">
                <img
                    src="{{ $notif['post_image'] }}"
                    alt="Pratinjau postingan"
                    class="rounded-3"
                    style="width: 52px; height: 52px; object-fit: cover; border: 1px solid var(--qc-border);"
                >
            </a>
        @endif

        @if ($isUnread)
            <form method="POST" action="{{ route('notifications.markRead') }}" class="d-inline">
                @csrf
                <input type="hidden" name="action" value="mark_one_read">
                <input type="hidden" name="notif_key" value="{{ $notif['key'] }}">
                <input type="hidden" name="current_filter" value="{{ $filter }}">
                <input type="hidden" name="redirect_to" value="notifications">
                <button type="submit" class="btn btn-sm btn-outline-success rounded-3 text-nowrap" title="Tandai sudah dibaca">
                    <i class="bi bi-check2 me-1"></i>Dibaca
                </button>
            </form>
        @else
            <a href="{{ $notif['link'] }}" class="btn btn-sm btn-light border rounded-3 text-nowrap" style="color: var(--qc-sage-text);">
                Buka
            </a>
        @endif
    </div>
</div>
