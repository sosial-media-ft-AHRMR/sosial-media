@extends('layouts.admin')

@push('styles')
<style>
    .qc-post-thumb {
        width: 82px;
        height: 62px;
        border-radius: 12px;
        overflow: hidden;
        border: 1px solid var(--qc-border);
        background-color: var(--qc-soft-surface);
        display: flex;
        align-items: center;
        justify-content: center;
        cursor: pointer;
        position: relative;
        transition: transform 0.22s ease, box-shadow 0.22s ease;
    }
    .qc-post-thumb:hover {
        transform: scale(1.05);
        box-shadow: 0 8px 18px rgba(22, 85, 64, 0.16);
    }
    .qc-post-thumb img {
        width: 100%;
        height: 100%;
        object-fit: cover;
        display: block;
    }
    .qc-post-thumb-empty {
        width: 82px;
        height: 62px;
        border-radius: 12px;
        border: 1px dashed rgba(130, 168, 108, 0.65);
        background-color: var(--qc-soft-surface);
        color: var(--qc-sage-text);
        display: flex;
        flex-direction: column;
        align-items: center;
        justify-content: center;
        font-size: 0.65rem;
        text-align: center;
    }
</style>
@endpush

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
            <h2 class="h6 fw-bold mb-0" style="color: var(--qc-dark);">Daftar Postingan Pengguna</h2>
            <small style="color: var(--qc-sage-text);">Total ditampilkan: <strong>{{ count($posts) }}</strong> postingan</small>
        </div>

        <form method="GET" action="{{ route('posts.index') }}" class="d-flex gap-2">
            <input
                type="text"
                name="q"
                value="{{ $search }}"
                class="form-control form-control-sm rounded-3"
                placeholder="Cari penulis, caption, lokasi..."
                style="min-width: 240px; border-color: var(--qc-border);"
            >
            <button type="submit" class="btn btn-sm btn-qc px-3">
                <i class="bi bi-search"></i>
            </button>
            @if ($search !== '')
                <a href="{{ route('posts.index') }}" class="btn btn-sm btn-outline-secondary rounded-3">Reset</a>
            @endif
        </form>
    </div>

    <div class="table-responsive">
        <table class="table table-hover align-middle mb-0">
            <thead>
                <tr>
                    <th class="ps-4">No</th>
                    <th>Gambar</th>
                    <th>Penulis</th>
                    <th>Caption</th>
                    <th>Lokasi</th>
                    <th>Waktu</th>
                    <th class="pe-4 text-end">Aksi</th>
                </tr>
            </thead>
            <tbody>
                @if (empty($posts))
                    <tr>
                        <td colspan="7" class="text-center py-5" style="color: var(--qc-sage-text);">
                            <i class="bi bi-images fs-3 d-block mb-2"></i>
                            Belum ada data postingan.
                        </td>
                    </tr>
                @else
                    @foreach ($posts as $index => $post)
                        <tr>
                            <td class="ps-4">{{ $index + 1 }}</td>
                            <td>
                                @if (!empty($post['image_url']))
                                    <button
                                        type="button"
                                        class="qc-post-thumb p-0 border-0"
                                        data-bs-toggle="modal"
                                        data-bs-target="#qcPostPreviewModal"
                                        data-author="{{ $post['author_name'] }}"
                                        data-handle="{{ $post['author_handle'] }}"
                                        data-caption="{{ $post['caption'] }}"
                                        data-location="{{ $post['location'] }}"
                                        data-time="{{ $post['created_at_formatted'] }}"
                                        data-likes="{{ $post['total_likes'] }}"
                                        data-comments="{{ $post['total_comments'] }}"
                                        data-image="{{ $post['image_url'] }}"
                                        data-likes-list="{{ json_encode($post['likes_list']) }}"
                                        data-comments-list="{{ json_encode($post['comments_list']) }}"
                                        title="Klik untuk melihat postingan lengkap"
                                    >
                                        <img
                                            src="{{ $post['image_url'] }}"
                                            alt="Gambar postingan oleh {{ $post['author_name'] }}"
                                            onerror="this.style.display='none'; this.nextElementSibling.style.display='flex';"
                                        >
                                        <span class="qc-post-thumb-empty border-0 w-100 h-100" style="display: none;">
                                            <i class="bi bi-image-alt fs-6"></i>
                                            <span>Gagal muat</span>
                                        </span>
                                    </button>
                                @else
                                    <div class="qc-post-thumb-empty">
                                        <i class="bi bi-image fs-6 mb-1"></i>
                                        <span>Tanpa foto</span>
                                    </div>
                                @endif
                            </td>
                            <td>
                                <div class="fw-semibold" style="color: var(--qc-dark);">{{ $post['author_name'] }}</div>
                                <small style="color: var(--qc-teal);">{{ $post['author_handle'] }}</small>
                            </td>
                            <td style="max-width: 320px;">
                                <div>{{ $post['caption'] }}</div>
                                <small style="color: var(--qc-sage-text); font-size: 0.74rem;">
                                    <i class="bi bi-heart-fill text-danger me-1"></i>{{ $post['total_likes'] }}
                                    &nbsp;&bull;&nbsp;
                                    <i class="bi bi-chat-fill me-1" style="color: var(--qc-teal);"></i>{{ $post['total_comments'] }}
                                </small>
                            </td>
                            <td>
                                @if ($post['has_location'])
                                    <span class="qc-chip text-nowrap"><i class="bi bi-geo-alt-fill me-1"></i>{{ $post['location'] }}</span>
                                @else
                                    <span class="text-muted">-</span>
                                @endif
                            </td>
                            <td class="text-nowrap" style="color: var(--qc-sage-text);">{{ $post['created_at_formatted'] }}</td>
                            <td class="pe-4 text-end text-nowrap">
                                <button
                                    type="button"
                                    class="btn btn-sm btn-outline-success rounded-3 me-1"
                                    data-bs-toggle="modal"
                                    data-bs-target="#qcPostPreviewModal"
                                    data-author="{{ $post['author_name'] }}"
                                    data-handle="{{ $post['author_handle'] }}"
                                    data-caption="{{ $post['caption'] }}"
                                    data-location="{{ $post['location'] }}"
                                    data-time="{{ $post['created_at_formatted'] }}"
                                    data-likes="{{ $post['total_likes'] }}"
                                    data-comments="{{ $post['total_comments'] }}"
                                    data-image="{{ $post['image_url'] ?? '' }}"
                                    data-likes-list="{{ json_encode($post['likes_list']) }}"
                                    data-comments-list="{{ json_encode($post['comments_list']) }}"
                                    title="Lihat Postingan Lengkap"
                                >
                                    <i class="bi bi-eye me-1"></i>Lihat
                                </button>
                                <form
                                    method="POST"
                                    action="{{ route('posts.destroy', ['id' => $post['id']]) }}"
                                    class="d-inline"
                                    onsubmit="return confirm('Yakin ingin menghapus postingan ini?');"
                                >
                                    @csrf
                                    @method('DELETE')
                                    <button type="submit" class="btn btn-sm btn-outline-danger rounded-3 text-nowrap">
                                        <i class="bi bi-trash me-1"></i>Hapus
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

<!-- Modal Pratinjau Postingan Lengkap -->
<div class="modal fade" id="qcPostPreviewModal" tabindex="-1" aria-labelledby="qcPostPreviewLabel" aria-hidden="true">
    <div class="modal-dialog modal-dialog-centered modal-dialog-scrollable modal-md">
        <div class="modal-content border-0 shadow-lg" style="border-radius: 22px; overflow: hidden;">
            <div class="modal-header border-bottom" style="background-color: var(--qc-soft-surface); border-color: var(--qc-border) !important;">
                <div>
                    <h5 class="modal-title fw-bold mb-0" id="qcPostPreviewLabel" style="color: var(--qc-dark);">Detail Postingan</h5>
                    <small id="qcModalHandle" style="color: var(--qc-teal);"></small>
                </div>
                <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Tutup"></button>
            </div>
            <div class="modal-body p-0 bg-white">
                <div id="qcModalImageWrap" class="bg-light d-flex align-items-center justify-content-center" style="max-height: 420px; overflow: hidden;">
                    <img id="qcModalImage" src="" alt="Pratinjau Postingan" class="w-100" style="max-height: 420px; object-fit: contain; background: #F3F8F1;">
                </div>
                <div id="qcModalNoImage" class="py-5 text-center d-none" style="background-color: var(--qc-soft-surface); color: var(--qc-sage-text);">
                    <i class="bi bi-image fs-1 d-block mb-2"></i>
                    <span class="small">Postingan ini tidak memiliki gambar</span>
                </div>
                <div class="p-4">
                    <div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-2">
                        <span class="qc-chip" id="qcModalLocationWrap">
                            <i class="bi bi-geo-alt-fill me-1"></i><span id="qcModalLocation">-</span>
                        </span>
                        <small id="qcModalTime" style="color: var(--qc-sage-text);"></small>
                    </div>
                    <p id="qcModalCaption" class="mb-3" style="color: #1A2B22; white-space: pre-wrap;"></p>
                    <div class="d-flex gap-3 small pt-2 border-top mb-3" style="border-color: rgba(174, 208, 155, 0.45) !important; color: var(--qc-sage-text);">
                        <span><i class="bi bi-heart-fill text-danger me-1"></i><strong id="qcModalLikes">0</strong> Like</span>
                        <span><i class="bi bi-chat-fill me-1" style="color: var(--qc-teal);"></i><strong id="qcModalComments">0</strong> Komentar</span>
                    </div>

                    <div class="mb-3">
                        <div class="small fw-semibold mb-2" style="color: var(--qc-dark);">
                            <i class="bi bi-heart-fill text-danger me-1"></i>Disukai oleh
                        </div>
                        <div id="qcModalLikesList" class="d-flex flex-wrap gap-1"></div>
                    </div>

                    <div>
                        <div class="small fw-semibold mb-2" style="color: var(--qc-dark);">
                            <i class="bi bi-chat-dots-fill me-1" style="color: var(--qc-teal);"></i>Komentar
                        </div>
                        <div id="qcModalCommentsList" class="d-flex flex-column gap-2"></div>
                    </div>
                </div>
            </div>
        </div>
    </div>
</div>
@endsection

@push('scripts')
<script>
document.addEventListener('DOMContentLoaded', function () {
    const modalEl = document.getElementById('qcPostPreviewModal');
    if (!modalEl) return;

    modalEl.addEventListener('show.bs.modal', function (event) {
        const trigger = event.relatedTarget;
        if (!trigger) return;

        const author = trigger.getAttribute('data-author') || '-';
        const handle = trigger.getAttribute('data-handle') || '';
        const caption = trigger.getAttribute('data-caption') || '-';
        const location = trigger.getAttribute('data-location') || '-';
        const time = trigger.getAttribute('data-time') || '-';
        const likes = trigger.getAttribute('data-likes') || '0';
        const comments = trigger.getAttribute('data-comments') || '0';
        const image = trigger.getAttribute('data-image') || '';

        let likesList = [];
        let commentsList = [];
        try { likesList = JSON.parse(trigger.getAttribute('data-likes-list') || '[]'); } catch (e) { likesList = []; }
        try { commentsList = JSON.parse(trigger.getAttribute('data-comments-list') || '[]'); } catch (e) { commentsList = []; }

        document.getElementById('qcPostPreviewLabel').textContent = author;
        document.getElementById('qcModalHandle').textContent = handle;
        document.getElementById('qcModalCaption').textContent = caption;
        document.getElementById('qcModalLocation').textContent = location;
        document.getElementById('qcModalTime').textContent = time;
        document.getElementById('qcModalLikes').textContent = likes;
        document.getElementById('qcModalComments').textContent = comments;

        const locWrap = document.getElementById('qcModalLocationWrap');
        locWrap.style.display = (location && location !== '-') ? 'inline-block' : 'none';

        const imgWrap = document.getElementById('qcModalImageWrap');
        const noImg = document.getElementById('qcModalNoImage');
        const imgEl = document.getElementById('qcModalImage');

        if (image) {
            imgEl.src = image;
            imgWrap.classList.remove('d-none');
            noImg.classList.add('d-none');
        } else {
            imgEl.removeAttribute('src');
            imgWrap.classList.add('d-none');
            noImg.classList.remove('d-none');
        }

        const likesContainer = document.getElementById('qcModalLikesList');
        likesContainer.innerHTML = '';
        if (!Array.isArray(likesList) || likesList.length === 0) {
            const emptyLike = document.createElement('span');
            emptyLike.className = 'small text-muted';
            emptyLike.textContent = 'Belum ada yang menyukai.';
            likesContainer.appendChild(emptyLike);
        } else {
            likesList.forEach(function (item) {
                const pill = document.createElement('span');
                pill.className = 'qc-chip';
                const labelName = item.name || '-';
                const labelHandle = item.handle ? ' (' + item.handle + ')' : '';
                pill.textContent = labelName + labelHandle;
                likesContainer.appendChild(pill);
            });
        }

        const commentsContainer = document.getElementById('qcModalCommentsList');
        commentsContainer.innerHTML = '';
        if (!Array.isArray(commentsList) || commentsList.length === 0) {
            const emptyComment = document.createElement('div');
            emptyComment.className = 'small text-muted';
            emptyComment.textContent = 'Belum ada komentar.';
            commentsContainer.appendChild(emptyComment);
        } else {
            commentsList.forEach(function (item) {
                const box = document.createElement('div');
                box.className = 'p-2 rounded-3 border';
                box.style.backgroundColor = '#F7FBF4';
                box.style.borderColor = 'rgba(174, 208, 155, 0.55)';

                const header = document.createElement('div');
                header.className = 'd-flex justify-content-between align-items-center gap-2 mb-1';

                const who = document.createElement('div');
                who.className = 'small fw-semibold';
                who.style.color = '#134D39';
                who.textContent = (item.name || '-') + (item.handle ? ' (' + item.handle + ')' : '');

                const when = document.createElement('small');
                when.className = 'text-muted';
                when.style.fontSize = '0.7rem';
                when.textContent = item.created_at || '';

                const body = document.createElement('div');
                body.className = 'small';
                body.style.color = '#1A2B22';
                body.style.whiteSpace = 'pre-wrap';
                body.textContent = item.comment_text || '';

                header.appendChild(who);
                header.appendChild(when);
                box.appendChild(header);
                box.appendChild(body);
                commentsContainer.appendChild(box);
            });
        }
    });
});
</script>
@endpush
