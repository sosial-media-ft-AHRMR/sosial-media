<?php

namespace App\Http\Controllers;

use App\Services\FirebaseUserSyncService;
use App\Services\QcumberMediaService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Throwable;

class UserController extends Controller
{
    public function index(Request $request)
    {
        $search = trim((string) $request->query('q', ''));
        $onlyFcm = $request->query('fcm') === '1';
        $users = [];
        $queryError = null;

        try {
            $query = DB::table('users')
                ->select([
                    'uid',
                    'name',
                    'username',
                    'email',
                    DB::raw("CASE WHEN photo_url LIKE 'data:image/%' THEN '__data__' ELSE photo_url END AS photo_url"),
                    'bio',
                    'fcm_token',
                    'created_at',
                ])
                ->orderByDesc('created_at');

            if ($onlyFcm) {
                $query->whereNotNull('fcm_token')->where('fcm_token', '!=', '');
            }

            if ($search !== '') {
                $like = '%' . $search . '%';
                $query->where(static function ($q) use ($like) {
                    $q->where('uid', 'like', $like)
                        ->orWhere('name', 'like', $like)
                        ->orWhere('username', 'like', $like)
                        ->orWhere('email', 'like', $like);
                });
            }

            $rows = $query->get();
            foreach ($rows as $row) {
                $name = (string) ($row->name ?? '-');
                $users[] = [
                    'uid' => (string) ($row->uid ?? ''),
                    'name' => $name,
                    'initial' => mb_strtoupper(mb_substr($name, 0, 1)),
                    'handle' => '@' . ltrim((string) ($row->username ?? ''), '@'),
                    'email' => (string) ($row->email ?? '-'),
                    'bio' => trim((string) ($row->bio ?? '')),
                    'photo_url' => QcumberMediaService::resolveMediaUrl($row->photo_url ?? null, $request, 'user', $row->uid),
                    'has_fcm' => trim((string) ($row->fcm_token ?? '')) !== '',
                    'created_at_formatted' => QcumberMediaService::formatDatetime($row->created_at ?? null),
                ];
            }
        } catch (Throwable $e) {
            $queryError = 'Gagal memuat data users: ' . $e->getMessage();
        }

        return view('admin.users', [
            'pageTitle' => $onlyFcm ? 'Perangkat & Token FCM' : 'Data Users',
            'activePage' => $onlyFcm ? 'fcm' : 'users',
            'search' => $search,
            'onlyFcm' => $onlyFcm,
            'users' => $users,
            'queryError' => $queryError,
        ]);
    }
}
