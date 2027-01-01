<?php

namespace App\Providers;

use App\Services\AdminNotificationService;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\View;
use Illuminate\Support\ServiceProvider;
use Throwable;

class AppServiceProvider extends ServiceProvider
{
    public function register()
    {
        //
    }

    public function boot()
    {
        View::composer('layouts.admin', static function ($view) {
            $request = request();
            $dbError = null;
            $dbLatencyMs = 0;

            try {
                $t0 = microtime(true);
                DB::connection()->getPdo();
                $dbLatencyMs = (int) max(1, round((microtime(true) - $t0) * 1000));
            } catch (Throwable $e) {
                $dbError = 'Koneksi ke database "' . config('database.connections.mysql.database')
                    . '" gagal: ' . $e->getMessage()
                    . '. Pastikan service Apache dan MySQL di XAMPP Control Panel sudah aktif dan database db_qcumber sudah tersedia.';
            }

            $notifService = app(AdminNotificationService::class);
            $headerNotifications = $dbError === null ? $notifService->fetch($request, 15) : [];
            $unreadNotifCount = 0;
            foreach ($headerNotifications as $hn) {
                if (!empty($hn['is_unread'])) {
                    $unreadNotifCount++;
                }
            }

            $navUsersCount = 0;
            $navPostsCount = 0;
            $navStoriesCount = 0;
            $navPendingReportsCount = 0;
            $navBroadcastUsers = [];

            if ($dbError === null) {
                try {
                    $navUsersCount = (int) DB::table('users')->count();
                    $navPostsCount = (int) DB::table('posts')->count();
                    $navStoriesCount = (int) DB::table('stories')->count();
                    $navPendingReportsCount = (int) DB::table('reports')->where('status', 'Pending')->count();
                    $navBroadcastUsers = DB::table('users')
                        ->select(['uid', 'name', 'username', 'fcm_token'])
                        ->orderBy('name')
                        ->limit(50)
                        ->get()
                        ->map(static fn ($u) => [
                            'uid' => (string) $u->uid,
                            'name' => (string) $u->name,
                            'handle' => '@' . ltrim((string) ($u->username ?? ''), '@'),
                            'has_token' => trim((string) ($u->fcm_token ?? '')) !== '',
                        ])
                        ->all();
                } catch (Throwable) {
                    // Biarkan default 0 jika sebagian tabel belum diimpor
                }
            }

            $view->with([
                'adminName' => (string) $request->session()->get('admin_username', 'Admin'),
                'dbError' => $dbError,
                'dbLatencyMs' => $dbLatencyMs,
                'unreadNotifCount' => $unreadNotifCount,
                'dropdownNotifications' => array_slice($headerNotifications, 0, 5),
                'navUsersCount' => $navUsersCount,
                'navPostsCount' => $navPostsCount,
                'navStoriesCount' => $navStoriesCount,
                'navPendingReportsCount' => $navPendingReportsCount,
                'navBroadcastUsers' => $navBroadcastUsers,
            ]);
        });
    }
}
