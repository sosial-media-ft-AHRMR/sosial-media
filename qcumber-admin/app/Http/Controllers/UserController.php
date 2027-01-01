<?php

namespace App\Http\Controllers;

use App\Services\FirebaseUserSyncService;
use App\Services\QcumberMediaService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Throwable;

class UserController extends Controller
{
    public function index(Request $request, FirebaseUserSyncService $syncService)
    {
        $syncService->sync($request);

        $search = trim((string) $request->query('q', ''));
        $users = [];
        $queryError = null;

        try {
            $query = DB::table('users')
                ->select(['uid', 'name', 'username', 'email', 'created_at'])
                ->orderByDesc('created_at');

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
                $users[] = [
                    'uid' => (string) ($row->uid ?? ''),
                    'name' => (string) ($row->name ?? '-'),
                    'handle' => '@' . ltrim((string) ($row->username ?? ''), '@'),
                    'email' => (string) ($row->email ?? '-'),
                    'created_at_formatted' => QcumberMediaService::formatDatetime($row->created_at ?? null),
                ];
            }
        } catch (Throwable $e) {
            $queryError = 'Gagal memuat data users: ' . $e->getMessage();
        }

        return view('admin.users', [
            'pageTitle' => 'Data Users',
            'activePage' => 'users',
            'search' => $search,
            'users' => $users,
            'queryError' => $queryError,
        ]);
    }
}
