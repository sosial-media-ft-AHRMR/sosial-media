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
            try {
                DB::connection()->getPdo();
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

            $view->with([
                'adminName' => (string) $request->session()->get('admin_username', 'Admin'),
                'dbError' => $dbError,
                'unreadNotifCount' => $unreadNotifCount,
                'dropdownNotifications' => array_slice($headerNotifications, 0, 5),
            ]);
        });
    }
}
