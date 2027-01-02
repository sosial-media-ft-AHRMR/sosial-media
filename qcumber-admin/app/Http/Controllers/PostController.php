<?php

namespace App\Http\Controllers;

use App\Services\FirebaseUserSyncService;
use App\Services\QcumberMediaService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Throwable;

class PostController extends Controller
{
    public function index(Request $request)
    {
        $search = trim((string) $request->query('q', ''));
        $posts = [];
        $queryError = null;

        try {
            $query = DB::table('posts as p')
                ->leftJoin('users as u', 'p.user_uid', '=', 'u.uid')
                ->select([
                    'p.id',
                    'p.user_uid',
                    DB::raw('COALESCE(u.name, p.user_uid) AS author_name'),
                    'u.username AS author_username',
                    'p.caption',
                    DB::raw("CASE WHEN p.image_url LIKE 'data:image/%' THEN '__data__' ELSE p.image_url END AS image_url"),
                    'p.location_name',
                    'p.created_at',
                    DB::raw('(SELECT COUNT(*) FROM likes l WHERE l.post_id = p.id) AS total_likes'),
                    DB::raw('(SELECT COUNT(*) FROM comments c WHERE c.post_id = p.id) AS total_comments'),
                ])
                ->orderByDesc('p.created_at');

            if ($search !== '') {
                $like = '%' . $search . '%';
                $query->where(static function ($q) use ($like) {
                    $q->where('p.caption', 'like', $like)
                        ->orWhere('p.location_name', 'like', $like)
                        ->orWhere('u.name', 'like', $like)
                        ->orWhere('u.username', 'like', $like);
                });
            }

            $rows = $query->get();
            $postIds = [];
            foreach ($rows as $row) {
                $postIds[] = (int) $row->id;
            }

            $likesByPost = [];
            $commentsByPost = [];

            if (!empty($postIds)) {
                $likeRows = DB::table('likes as l')
                    ->leftJoin('users as u', 'l.user_uid', '=', 'u.uid')
                    ->whereIn('l.post_id', $postIds)
                    ->orderByDesc('l.id')
                    ->select([
                        'l.post_id',
                        DB::raw('COALESCE(u.name, l.user_uid) AS name'),
                        'u.username',
                        'l.user_uid',
                    ])
                    ->get();

                foreach ($likeRows as $lr) {
                    $pid = (int) $lr->post_id;
                    $uname = ltrim((string) ($lr->username ?? ''), '@');
                    $likesByPost[$pid][] = [
                        'name' => (string) ($lr->name ?? '-'),
                        'handle' => $uname !== '' ? '@' . $uname : (string) ($lr->user_uid ?? ''),
                    ];
                }

                $commentRows = DB::table('comments as c')
                    ->leftJoin('users as u', 'c.user_uid', '=', 'u.uid')
                    ->whereIn('c.post_id', $postIds)
                    ->orderBy('c.created_at', 'asc')
                    ->orderBy('c.id', 'asc')
                    ->select([
                        'c.post_id',
                        DB::raw('COALESCE(u.name, c.user_uid) AS name'),
                        'u.username',
                        'c.user_uid',
                        'c.comment_text',
                        'c.created_at',
                    ])
                    ->get();

                foreach ($commentRows as $cr) {
                    $pid = (int) $cr->post_id;
                    $uname = ltrim((string) ($cr->username ?? ''), '@');
                    $commentsByPost[$pid][] = [
                        'name' => (string) ($cr->name ?? '-'),
                        'handle' => $uname !== '' ? '@' . $uname : (string) ($cr->user_uid ?? ''),
                        'comment_text' => (string) ($cr->comment_text ?? ''),
                        'created_at' => QcumberMediaService::formatDatetime($cr->created_at ?? null),
                    ];
                }
            }

            foreach ($rows as $row) {
                $pid = (int) $row->id;
                $posts[] = [
                    'id' => $pid,
                    'author_name' => (string) ($row->author_name ?? '-'),
                    'author_handle' => !empty($row->author_username)
                        ? '@' . ltrim((string) $row->author_username, '@')
                        : (string) ($row->user_uid ?? ''),
                    'caption' => ($row->caption ?? '') !== '' ? (string) $row->caption : '-',
                    'location' => !empty($row->location_name) ? (string) $row->location_name : '-',
                    'has_location' => !empty($row->location_name),
                    'image_url' => QcumberMediaService::resolveMediaUrl($row->image_url ?? null, $request, 'post', $pid),
                    'created_at_formatted' => QcumberMediaService::formatDatetime($row->created_at ?? null),
                    'total_likes' => (int) ($row->total_likes ?? 0),
                    'total_comments' => (int) ($row->total_comments ?? 0),
                    'likes_list' => $likesByPost[$pid] ?? [],
                    'comments_list' => $commentsByPost[$pid] ?? [],
                ];
            }
        } catch (Throwable $e) {
            $queryError = 'Gagal memuat data postingan: ' . $e->getMessage();
        }

        return view('admin.posts', [
            'pageTitle' => 'Data Postingan',
            'activePage' => 'posts',
            'search' => $search,
            'posts' => $posts,
            'queryError' => $queryError,
        ]);
    }

    public function destroy(int $id, FirebaseUserSyncService $syncService)
    {
        if ($id <= 0) {
            return redirect()->route('posts.index')->with('flash_error', 'ID postingan tidak valid.');
        }

        try {
            $postRow = DB::table('posts')->where('id', $id)->first();
            $affected = DB::transaction(static function () use ($id): int {
                DB::table('likes')->where('post_id', $id)->delete();
                DB::table('comments')->where('post_id', $id)->delete();
                return DB::table('posts')->where('id', $id)->delete();
            });

            if ($affected > 0) {
                if ($postRow && property_exists($postRow, 'firebase_id') && !empty($postRow->firebase_id)) {
                    $syncService->deleteFirestoreDocument('posts', (string) $postRow->firebase_id);
                }
                FirebaseUserSyncService::forgetHeaderCache();
                return redirect()->route('posts.index')->with('flash_success', 'Postingan #' . $id . ' berhasil dihapus.');
            }

            return redirect()->route('posts.index')->with('flash_error', 'Postingan gagal dihapus atau tidak ditemukan.');
        } catch (Throwable $e) {
            return redirect()->route('posts.index')->with('flash_error', 'Database error: ' . $e->getMessage());
        }
    }

    public function stories(Request $request)
    {
        $stories = [];
        $queryError = null;

        try {
            $rows = DB::table('stories as s')
                ->leftJoin('users as u', 's.user_uid', '=', 'u.uid')
                ->select([
                    's.id',
                    's.user_uid',
                    DB::raw('COALESCE(u.name, s.user_uid) AS author_name'),
                    'u.username AS author_username',
                    DB::raw("CASE WHEN s.image_url LIKE 'data:image/%' THEN '__data__' ELSE s.image_url END AS image_url"),
                    's.caption',
                    's.created_at',
                    's.expires_at',
                ])
                ->orderByDesc('s.created_at')
                ->get();

            foreach ($rows as $row) {
                $stories[] = [
                    'id' => (int) $row->id,
                    'author_name' => (string) ($row->author_name ?? '-'),
                    'author_handle' => !empty($row->author_username)
                        ? '@' . ltrim((string) $row->author_username, '@')
                        : (string) ($row->user_uid ?? ''),
                    'caption' => ($row->caption ?? '') !== '' ? (string) $row->caption : '-',
                    'image_url' => QcumberMediaService::resolveMediaUrl($row->image_url ?? null, $request, 'story', $row->id),
                    'created_at_formatted' => QcumberMediaService::formatDatetime($row->created_at ?? null),
                    'expires_at_formatted' => QcumberMediaService::formatDatetime($row->expires_at ?? null),
                ];
            }
        } catch (Throwable $e) {
            $queryError = 'Gagal memuat data cerita (stories): ' . $e->getMessage();
        }

        return view('admin.stories', [
            'pageTitle' => 'Data Cerita (Stories 24 Jam)',
            'activePage' => 'stories',
            'stories' => $stories,
            'queryError' => $queryError,
        ]);
    }

    public function destroyStory(int $id, FirebaseUserSyncService $syncService)
    {
        if ($id <= 0) {
            return redirect()->route('stories.index')->with('flash_error', 'ID story tidak valid.');
        }

        try {
            $storyRow = DB::table('stories')->where('id', $id)->first();
            $affected = DB::table('stories')->where('id', $id)->delete();
            if ($affected > 0) {
                if ($storyRow && property_exists($storyRow, 'firebase_id') && !empty($storyRow->firebase_id)) {
                    $syncService->deleteFirestoreDocument('stories', (string) $storyRow->firebase_id);
                }
                FirebaseUserSyncService::forgetHeaderCache();
                return redirect()->route('stories.index')->with('flash_success', 'Story #' . $id . ' berhasil dihapus.');
            }
            return redirect()->route('stories.index')->with('flash_error', 'Story tidak ditemukan.');
        } catch (Throwable $e) {
            return redirect()->route('stories.index')->with('flash_error', 'Database error: ' . $e->getMessage());
        }
    }
}
