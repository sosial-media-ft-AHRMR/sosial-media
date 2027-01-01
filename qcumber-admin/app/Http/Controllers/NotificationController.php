<?php

namespace App\Http\Controllers;

use App\Services\AdminNotificationService;
use App\Services\FirebaseUserSyncService;
use App\Services\QcumberMediaService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Throwable;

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
            'pageTitle' => 'Notifikasi & Broadcast Push',
            'activePage' => 'notifications',
            'filter' => $filter,
            'unreadTotal' => $unreadTotal,
            'readTotal' => $readTotal,
            'unreadVisible' => $unreadVisible,
            'readVisible' => $readVisible,
            'broadcastHistory' => self::readBroadcastHistory(15),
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
            $redirect->with('flash_success', $flashMsg);
        }
        return $redirect;
    }

    public function broadcast(Request $request)
    {
        $title = trim((string) $request->input('title', ''));
        $body = trim((string) $request->input('body', ''));
        $targetUid = trim((string) $request->input('target_uid', 'all'));
        $redirectTo = (string) $request->input('redirect_to', 'dashboard');
        $backRoute = $redirectTo === 'notifications' ? 'notifications.index' : 'dashboard';

        if ($title === '' || $body === '') {
            return redirect()
                ->route($backRoute)
                ->with('flash_error', 'Judul dan isi pesan notifikasi wajib diisi.');
        }

        $sentCount = 0;
        $targetLabel = 'Semua User';
        $statusNote = 'Tercatat di log broadcast Admin';

        try {
            $targetsQuery = DB::table('users')
                ->select(['uid', 'name', 'fcm_token'])
                ->whereNotNull('fcm_token')
                ->where('fcm_token', '!=', '');

            if ($targetUid !== '' && $targetUid !== 'all') {
                $targetsQuery->where('uid', $targetUid);
                $userRow = DB::table('users')->where('uid', $targetUid)->first();
                if ($userRow) {
                    $targetLabel = (string) ($userRow->name ?? $targetUid);
                }
            }

            $targets = $targetsQuery->get();
            $fcmHelper = dirname(base_path()) . DIRECTORY_SEPARATOR . 'qcumber-api' . DIRECTORY_SEPARATOR . 'config' . DIRECTORY_SEPARATOR . 'fcm_helper.php';

            if (is_file($fcmHelper) && count($targets) > 0) {
                require_once $fcmHelper;
                $sa = function_exists('qcumber_fcm_find_service_account') ? qcumber_fcm_find_service_account() : null;
                if ($sa !== null && function_exists('qcumber_fcm_send_to_token')) {
                    foreach ($targets as $t) {
                        $res = qcumber_fcm_send_to_token(
                            (string) $t->fcm_token,
                            $title,
                            $body,
                            ['type' => 'fcm', 'title' => $title, 'body' => $body]
                        );
                        if (!empty($res['sent'])) {
                            $sentCount++;
                        }
                    }
                    $statusNote = "Terkirim ke {$sentCount} perangkat via FCM HTTP v1";
                } else {
                    $statusNote = count($targets) . ' perangkat terdaftar (menunggu Service Account JSON FCM)';
                }
            } else {
                $statusNote = count($targets) > 0
                    ? count($targets) . ' perangkat siap menerima push'
                    : 'Tercatat (belum ada user dengan FCM token aktif di MySQL)';
            }
        } catch (Throwable $e) {
            $statusNote = 'Tercatat lokal (' . $e->getMessage() . ')';
        }

        self::appendBroadcastHistory([
            'title' => $title,
            'body' => $body,
            'target' => $targetLabel,
            'sent_count' => $sentCount,
            'status' => $statusNote,
            'sent_at' => date('d M Y, H:i'),
        ]);

        return redirect()
            ->route($backRoute)
            ->with('flash_success', "Broadcast \"{$title}\" diproses ({$statusNote}).");
    }

    public static function readBroadcastHistory(int $limit = 15): array
    {
        $path = storage_path('app/qcumber_broadcasts.json');
        if (!is_file($path)) {
            return [];
        }
        $raw = @file_get_contents($path);
        $decoded = is_string($raw) ? json_decode($raw, true) : null;
        if (!is_array($decoded)) {
            return [];
        }
        return array_slice($decoded, 0, $limit);
    }

    private static function appendBroadcastHistory(array $entry): void
    {
        $dir = storage_path('app');
        if (!is_dir($dir)) {
            @mkdir($dir, 0775, true);
        }
        $history = self::readBroadcastHistory(50);
        array_unshift($history, $entry);
        $history = array_slice($history, 0, 50);
        @file_put_contents(
            $dir . DIRECTORY_SEPARATOR . 'qcumber_broadcasts.json',
            json_encode($history, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE)
        );
    }
}
