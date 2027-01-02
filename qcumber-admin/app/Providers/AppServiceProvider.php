<?php

namespace App\Providers;

use App\Services\AdminNotificationService;
use App\Services\FirebaseUserSyncService;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\URL;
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
        if (isset($_ENV['VERCEL']) || isset($_SERVER['VERCEL']) || getenv('VERCEL')) {
            URL::forceScheme('https');
        }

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
            $headerNotifications = $dbError === null ? $notifService->fetch($request, 8, true) : [];
            $unreadNotifCount = 0;
            foreach ($headerNotifications as $hn) {
                if (!empty($hn['is_unread'])) {
                    $unreadNotifCount++;
                }
            }

            $navMeta = ['users' => 0, 'posts' => 0, 'stories' => 0, 'pending_reports' => 0, 'broadcast_users' => []];
            if ($dbError === null) {
                $navMeta = Cache::remember('qcumber_admin_nav_meta', 15, static function () {
                    $meta = ['users' => 0, 'posts' => 0, 'stories' => 0, 'pending_reports' => 0, 'broadcast_users' => []];
                    try {
                        $counts = DB::selectOne("
                            SELECT
                                (SELECT COUNT(*) FROM users) AS users_cnt,
                                (SELECT COUNT(*) FROM posts) AS posts_cnt,
                                (SELECT COUNT(*) FROM stories) AS stories_cnt,
                                (SELECT COUNT(*) FROM reports WHERE status = 'Pending') AS pending_reports_cnt
                        ");
                        if ($counts) {
                            $meta['users'] = (int) ($counts->users_cnt ?? 0);
                            $meta['posts'] = (int) ($counts->posts_cnt ?? 0);
                            $meta['stories'] = (int) ($counts->stories_cnt ?? 0);
                            $meta['pending_reports'] = (int) ($counts->pending_reports_cnt ?? 0);
                        }
                        $meta['broadcast_users'] = DB::table('users')
                            ->select(['uid', 'name', 'username', DB::raw("CASE WHEN fcm_token IS NOT NULL AND fcm_token != '' THEN 1 ELSE 0 END AS has_token")])
                            ->orderBy('name')
                            ->limit(50)
                            ->get()
                            ->map(static fn ($u) => [
                                'uid' => (string) $u->uid,
                                'name' => (string) $u->name,
                                'handle' => '@' . ltrim((string) ($u->username ?? ''), '@'),
                                'has_token' => !empty($u->has_token),
                            ])
                            ->all();
                    } catch (Throwable) {
                        // Biarkan default 0
                    }
                    return $meta;
                });
            }

            $syncService = app(FirebaseUserSyncService::class);

            $view->with([
                'adminName' => (string) $request->session()->get('admin_username', 'Admin'),
                'dbError' => $dbError,
                'dbLatencyMs' => $dbLatencyMs,
                'unreadNotifCount' => $unreadNotifCount,
                'dropdownNotifications' => array_slice($headerNotifications, 0, 5),
                'navUsersCount' => $navMeta['users'],
                'navPostsCount' => $navMeta['posts'],
                'navStoriesCount' => $navMeta['stories'],
                'navPendingReportsCount' => $navMeta['pending_reports'],
                'navBroadcastUsers' => $navMeta['broadcast_users'],
                'needsBgSync' => $dbError === null && $syncService->needsBackgroundSync(),
            ]);
        });
    }
}
