<?php

namespace App\Http\Controllers;

use App\Services\AdminNotificationService;
use App\Services\FirebaseUserSyncService;
use App\Services\QcumberMediaService;
use Illuminate\Http\Request;

class NotificationController extends Controller
{
    private const ALLOWED_FILTERS = ['all', 'unread', 'read', 'report', 'activity'];

    public function index(
        Request $request,
        AdminNotificationService $notifService,
        FirebaseUserSyncService $syncService
    ) {
        $syncService->sync($request);

        $filter = (string) $request->query('filter', 'all');
        if (!in_array($filter, self::ALLOWED_FILTERS, true)) {
            $filter = 'all';
        }

        $allNotifications = $notifService->fetch($request, 60);
        $unreadTotal = 0;
        $readTotal = 0;

        foreach ($allNotifications as $idx => $item) {
            $allNotifications[$idx]['created_at_formatted'] = QcumberMediaService::formatDatetime($item['created_at'] ?? null);
            $allNotifications[$idx]['actor_initial'] = mb_strtoupper(mb_substr((string) ($item['actor_handle'] ?? 'Q'), 0, 1));
            if (!empty($item['is_unread'])) {
                $unreadTotal++;
            } else {
                $readTotal++;
            }
        }

        $filtered = array_values(array_filter($allNotifications, static function (array $item) use ($filter): bool {
            return match ($filter) {
                'unread' => !empty($item['is_unread']),
                'read' => empty($item['is_unread']),
                'report' => ($item['category'] ?? '') === 'report',
                'activity' => ($item['category'] ?? '') === 'activity',
                default => true,
            };
        }));

        $unreadVisible = [];
        $readVisible = [];
        foreach ($filtered as $item) {
            if (!empty($item['is_unread'])) {
                $unreadVisible[] = $item;
            } else {
                $readVisible[] = $item;
            }
        }

        return view('admin.notifications', [
            'pageTitle' => 'Notifikasi',
            'activePage' => 'notifications',
            'filter' => $filter,
            'unreadTotal' => $unreadTotal,
            'readTotal' => $readTotal,
            'unreadVisible' => $unreadVisible,
            'readVisible' => $readVisible,
        ]);
    }

    public function open(Request $request, AdminNotificationService $notifService)
    {
        $openKey = trim((string) $request->query('open_key', ''));
        $go = trim((string) $request->query('go', 'notifications'));

        if ($openKey !== '') {
            $notifService->markSingleRead($request, $openKey);
        }

        $routeName = match ($go) {
            'dashboard' => 'dashboard',
            'users' => 'users.index',
            'posts' => 'posts.index',
            'reports' => 'reports.index',
            default => 'notifications.index',
        };

        return redirect()->route($routeName);
    }

    public function markRead(Request $request, AdminNotificationService $notifService)
    {
        $action = (string) $request->input('action', '');
        $redirectTo = (string) $request->input('redirect_to', 'notifications');
        $keepFilter = trim((string) $request->input('current_filter', ''));

        $flashMsg = null;
        if ($action === 'mark_all_read') {
            $notifService->markAllRead($request);
            $flashMsg = 'Semua notifikasi telah ditandai sudah dibaca.';
        } elseif ($action === 'mark_one_read') {
            $notifKey = trim((string) $request->input('notif_key', ''));
            $notifService->markSingleRead($request, $notifKey);
        }

        $routeName = match ($redirectTo) {
            'dashboard' => 'dashboard',
            'users' => 'users.index',
            'posts' => 'posts.index',
            'reports' => 'reports.index',
            default => 'notifications.index',
        };

        $params = [];
        if ($routeName === 'notifications.index' && $keepFilter !== '' && $keepFilter !== 'all') {
            $params['filter'] = $keepFilter;
        }

        $redirect = redirect()->route($routeName, $params);
        if ($flashMsg !== null) {
            $redirect->with('flash_notif_success', $flashMsg);
        }
        return $redirect;
    }
}
