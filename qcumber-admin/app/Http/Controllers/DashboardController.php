<?php

namespace App\Http\Controllers;

use App\Services\FirebaseUserSyncService;
use App\Services\QcumberMediaService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Throwable;

class DashboardController extends Controller
{
    public function index(Request $request, FirebaseUserSyncService $syncService)
    {
        $totalUsers = 0;
        $usersWithFcm = 0;
        $totalPosts = 0;
        $totalStories = 0;
        $totalLikes = 0;
        $totalComments = 0;
        $totalReports = 0;
        $pendingReports = 0;
        $resolvedReports = 0;
        $postsWithPhoto = 0;
        $postsWithLocation = 0;
        $queryError = null;

        $moderationQueue = [];
        $topHashtags = [];
        $topLocations = [];
        $recentBroadcasts = [];
        $dbLatencyMs = 0;
        $mysqlVersion = '-';
        $trendData = [
            '7d' => ['labels' => [], 'users' => [], 'posts' => [], 'interactions' => [], 'peak' => 0, 'peakLabel' => '-'],
            '30d' => ['labels' => [], 'users' => [], 'posts' => [], 'interactions' => [], 'peak' => 0, 'peakLabel' => '-'],
            'all' => ['labels' => [], 'users' => [], 'posts' => [], 'interactions' => [], 'peak' => 0, 'peakLabel' => '-'],
        ];

        try {
            $t0 = microtime(true);
            $versionRow = DB::selectOne('SELECT VERSION() AS v');
            $dbLatencyMs = (int) max(1, round((microtime(true) - $t0) * 1000));
            $mysqlVersion = (string) ($versionRow->v ?? '-');

            $stats = DB::selectOne("
                SELECT
                    (SELECT COUNT(*) FROM users) AS total_users,
                    (SELECT COUNT(*) FROM users WHERE fcm_token IS NOT NULL AND fcm_token != '') AS users_with_fcm,
                    (SELECT COUNT(*) FROM posts) AS total_posts,
                    (SELECT COUNT(*) FROM posts WHERE image_url IS NOT NULL AND image_url != '') AS posts_with_photo,
                    (SELECT COUNT(*) FROM posts WHERE location_name IS NOT NULL AND location_name != '') AS posts_with_location,
                    (SELECT COUNT(*) FROM stories) AS total_stories,
                    (SELECT COUNT(*) FROM likes) AS total_likes,
                    (SELECT COUNT(*) FROM comments) AS total_comments,
                    (SELECT COUNT(*) FROM reports) AS total_reports,
                    (SELECT COUNT(*) FROM reports WHERE status = 'Pending') AS pending_reports,
                    (SELECT COUNT(*) FROM reports WHERE status = 'Selesai') AS resolved_reports
            ");

            if ($stats) {
                $totalUsers = (int) ($stats->total_users ?? 0);
                $usersWithFcm = (int) ($stats->users_with_fcm ?? 0);
                $totalPosts = (int) ($stats->total_posts ?? 0);
                $postsWithPhoto = (int) ($stats->posts_with_photo ?? 0);
                $postsWithLocation = (int) ($stats->posts_with_location ?? 0);
                $totalStories = (int) ($stats->total_stories ?? 0);
                $totalLikes = (int) ($stats->total_likes ?? 0);
                $totalComments = (int) ($stats->total_comments ?? 0);
                $totalReports = (int) ($stats->total_reports ?? 0);
                $pendingReports = (int) ($stats->pending_reports ?? 0);
                $resolvedReports = (int) ($stats->resolved_reports ?? 0);
            }

            // 1. Tren Aktivitas (7 hari, 30 hari, dan seluruh data dari 1 query gabungan)
            $trendData = $this->buildAllTrendDatasets();

            // 2. Hashtag & Lokasi terpopuler dari tabel posts
            $allPosts = DB::table('posts')
                ->select(['caption', 'location_name'])
                ->get();

            $hashtagCounts = [];
            $locationCounts = [];
            foreach ($allPosts as $p) {
                $caption = (string) ($p->caption ?? '');
                if (preg_match_all('/#([A-Za-z0-9_]+)/u', $caption, $matches)) {
                    foreach ($matches[1] as $tag) {
                        $key = '#' . $tag;
                        $hashtagCounts[$key] = ($hashtagCounts[$key] ?? 0) + 1;
                    }
                }
                $loc = trim((string) ($p->location_name ?? ''));
                if ($loc !== '') {
                    $locationCounts[$loc] = ($locationCounts[$loc] ?? 0) + 1;
                }
            }
            arsort($hashtagCounts);
            arsort($locationCounts);

            foreach (array_slice($hashtagCounts, 0, 5, true) as $tag => $cnt) {
                $topHashtags[] = ['label' => $tag, 'count' => $cnt];
            }
            foreach (array_slice($locationCounts, 0, 5, true) as $loc => $cnt) {
                $topLocations[] = ['label' => $loc, 'count' => $cnt];
            }

            // 3. Antrean Moderasi Konten & Laporan Live (dari reports + users)
            $reportRows = DB::table('reports as r')
                ->leftJoin('users as u', 'r.user_uid', '=', 'u.uid')
                ->select([
                    'r.id',
                    'r.user_uid',
                    'u.name AS reporter_name',
                    'u.username AS reporter_username',
                    DB::raw("CASE WHEN u.photo_url LIKE 'data:image/%' THEN '__data__' ELSE u.photo_url END AS reporter_photo"),
                    'r.category',
                    'r.description',
                    'r.status',
                    'r.created_at',
                ])
                ->orderByRaw("CASE r.status WHEN 'Pending' THEN 0 WHEN 'Diproses' THEN 1 ELSE 2 END")
                ->orderByDesc('r.created_at')
                ->limit(6)
                ->get();

            foreach ($reportRows as $row) {
                $status = (string) ($row->status ?? 'Pending');
                $name = (string) ($row->reporter_name ?: 'Anonim Qcumber');
                $handle = !empty($row->reporter_username)
                    ? '@' . ltrim((string) $row->reporter_username, '@')
                    : ($row->user_uid ? (string) $row->user_uid : '@user');

                $riskLabel = match ($status) {
                    'Selesai' => 'SELESAI',
                    'Diproses' => 'DIPROSES',
                    default => 'PENDING',
                };
                $riskClass = match ($status) {
                    'Selesai' => 'qc-badge-low',
                    'Diproses' => 'qc-badge-mid',
                    default => 'qc-badge-high',
                };

                $moderationQueue[] = [
                    'id' => (int) $row->id,
                    'code' => '#R' . str_pad((string) $row->id, 4, '0', STR_PAD_LEFT),
                    'reporter_name' => $name,
                    'reporter_handle' => $handle,
                    'reporter_initial' => mb_strtoupper(mb_substr($name, 0, 1)),
                    'reporter_photo' => QcumberMediaService::resolveMediaUrl($row->reporter_photo ?? null, $request, 'user', $row->user_uid),
                    'category' => (string) ($row->category ?: 'Laporan Umum'),
                    'description' => (string) ($row->description ?? '-'),
                    'status' => $status,
                    'risk_label' => $riskLabel,
                    'risk_class' => $riskClass,
                    'created_at_relative' => QcumberMediaService::formatRelativeTime($row->created_at ?? null),
                ];
            }
        } catch (Throwable $e) {
            $queryError = 'Sebagian tabel belum tersedia di database "' . config('database.connections.mysql.database') . '": ' . $e->getMessage();
        }

        $recentBroadcasts = NotificationController::readBroadcastHistory(5);
        $resolvedSla = $totalReports > 0
            ? (int) round((($totalReports - $pendingReports) / $totalReports) * 100)
            : 100;

        $totalInteraksi = $totalLikes + $totalComments;
        $totalContentActivity = max(1, $totalPosts + $totalComments + $totalLikes + $totalStories + $totalReports);
        $distribution = [
            ['label' => 'Like', 'value' => $totalLikes, 'percent' => round(($totalLikes / $totalContentActivity) * 100, 1)],
            ['label' => 'Komentar', 'value' => $totalComments, 'percent' => round(($totalComments / $totalContentActivity) * 100, 1)],
            ['label' => 'Postingan', 'value' => $totalPosts, 'percent' => round(($totalPosts / $totalContentActivity) * 100, 1)],
            ['label' => 'Cerita', 'value' => $totalStories, 'percent' => round(($totalStories / $totalContentActivity) * 100, 1)],
            ['label' => 'Laporan', 'value' => $totalReports, 'percent' => round(($totalReports / $totalContentActivity) * 100, 1)],
        ];

        $fcmConfigured = is_file(dirname(base_path()) . DIRECTORY_SEPARATOR . 'qcumber-api' . DIRECTORY_SEPARATOR . 'config' . DIRECTORY_SEPARATOR . 'firebase-service-account.json')
            || !empty(glob(dirname(base_path()) . DIRECTORY_SEPARATOR . 'qcumber-api' . DIRECTORY_SEPARATOR . 'config' . DIRECTORY_SEPARATOR . '*firebase-adminsdk*.json'));

        return view('admin.dashboard', [
            'pageTitle' => 'Dashboard Overview',
            'activePage' => 'dashboard',
            'totalUsers' => $totalUsers,
            'usersWithFcm' => $usersWithFcm,
            'totalPosts' => $totalPosts,
            'postsWithPhoto' => $postsWithPhoto,
            'postsWithLocation' => $postsWithLocation,
            'totalStories' => $totalStories,
            'totalLikes' => $totalLikes,
            'totalComments' => $totalComments,
            'totalInteraksi' => $totalInteraksi,
            'totalReports' => $totalReports,
            'pendingReports' => $pendingReports,
            'resolvedReports' => $resolvedReports,
            'resolvedSla' => $resolvedSla,
            'trendData' => $trendData,
            'distribution' => $distribution,
            'topHashtags' => $topHashtags,
            'topLocations' => $topLocations,
            'moderationQueue' => $moderationQueue,
            'recentBroadcasts' => $recentBroadcasts,
            'totalBroadcasts' => count(NotificationController::readBroadcastHistory(100)),
            'dbLatencyMs' => $dbLatencyMs,
            'mysqlVersion' => $mysqlVersion,
            'fcmConfigured' => $fcmConfigured,
            'fbSyncConfigured' => $syncService->isConfigured(),
            'fbSyncOk' => (bool) $request->session()->get('qcumber_fb_sync_ok', false),
            'fbSyncNote' => (string) $request->session()->get('qcumber_fb_sync_note', ''),
            'queryError' => $queryError,
        ]);
    }

    public function search(Request $request)
    {
        $q = trim((string) $request->query('q', ''));
        $users = [];
        $posts = [];
        $reports = [];
        $queryError = null;

        if ($q !== '') {
            try {
                $like = '%' . $q . '%';
                $users = DB::table('users')
                    ->select(['uid', 'name', 'username', 'email', 'created_at'])
                    ->where(static function ($w) use ($like) {
                        $w->where('name', 'like', $like)
                            ->orWhere('username', 'like', $like)
                            ->orWhere('email', 'like', $like)
                            ->orWhere('uid', 'like', $like);
                    })
                    ->orderByDesc('created_at')
                    ->limit(15)
                    ->get()
                    ->all();

                $posts = DB::table('posts as p')
                    ->leftJoin('users as u', 'p.user_uid', '=', 'u.uid')
                    ->select([
                        'p.id',
                        'p.caption',
                        'p.location_name',
                        DB::raw("CASE WHEN p.image_url LIKE 'data:image/%' THEN '__data__' ELSE p.image_url END AS image_url"),
                        'p.created_at',
                        DB::raw('COALESCE(u.name, p.user_uid) AS author_name'),
                        'u.username AS author_username',
                    ])
                    ->where(static function ($w) use ($like) {
                        $w->where('p.caption', 'like', $like)
                            ->orWhere('p.location_name', 'like', $like)
                            ->orWhere('u.name', 'like', $like)
                            ->orWhere('u.username', 'like', $like);
                    })
                    ->orderByDesc('p.created_at')
                    ->limit(15)
                    ->get()
                    ->map(static function ($row) use ($request) {
                        $row->resolved_image = QcumberMediaService::resolveMediaUrl($row->image_url ?? null, $request, 'post', $row->id);
                        return $row;
                    })
                    ->all();

                $reports = DB::table('reports as r')
                    ->leftJoin('users as u', 'r.user_uid', '=', 'u.uid')
                    ->select(['r.id', 'r.category', 'r.description', 'r.status', 'r.created_at', 'u.name AS reporter_name', 'u.username AS reporter_username'])
                    ->where(static function ($w) use ($like) {
                        $w->where('r.category', 'like', $like)
                            ->orWhere('r.description', 'like', $like)
                            ->orWhere('r.status', 'like', $like)
                            ->orWhere('u.name', 'like', $like);
                    })
                    ->orderByDesc('r.created_at')
                    ->limit(15)
                    ->get()
                    ->all();
            } catch (Throwable $e) {
                $queryError = 'Gagal mencari data: ' . $e->getMessage();
            }
        }

        return view('admin.search', [
            'pageTitle' => 'Pencarian Global',
            'activePage' => 'search',
            'q' => $q,
            'users' => $users,
            'posts' => $posts,
            'reports' => $reports,
            'queryError' => $queryError,
        ]);
    }

    public function systemStatus(Request $request, FirebaseUserSyncService $syncService)
    {
        $tables = [];
        $mysqlVersion = '-';
        $dbName = (string) config('database.connections.mysql.database');
        $dbLatencyMs = 0;
        $queryError = null;

        try {
            $t0 = microtime(true);
            $versionRow = DB::selectOne('SELECT VERSION() AS v');
            $dbLatencyMs = (int) max(1, round((microtime(true) - $t0) * 1000));
            $mysqlVersion = (string) ($versionRow->v ?? '-');

            foreach (['users', 'posts', 'comments', 'likes', 'reports', 'stories'] as $tbl) {
                try {
                    $cnt = (int) DB::table($tbl)->count();
                    $tables[] = ['name' => $tbl, 'rows' => $cnt, 'status' => 'Aktif'];
                } catch (Throwable) {
                    $tables[] = ['name' => $tbl, 'rows' => 0, 'status' => 'Belum Ada'];
                }
            }
        } catch (Throwable $e) {
            $queryError = 'Gagal memeriksa status database: ' . $e->getMessage();
        }

        $apiDir = dirname(base_path()) . DIRECTORY_SEPARATOR . 'qcumber-api';
        $fcmConfigured = is_file($apiDir . DIRECTORY_SEPARATOR . 'config' . DIRECTORY_SEPARATOR . 'firebase-service-account.json')
            || !empty(glob($apiDir . DIRECTORY_SEPARATOR . 'config' . DIRECTORY_SEPARATOR . '*firebase-adminsdk*.json'));

        return view('admin.system', [
            'pageTitle' => 'Status Server & Database',
            'activePage' => 'system',
            'dbName' => $dbName,
            'mysqlVersion' => $mysqlVersion,
            'dbLatencyMs' => $dbLatencyMs,
            'phpVersion' => PHP_VERSION,
            'laravelVersion' => app()->version(),
            'tables' => $tables,
            'apiExists' => is_dir($apiDir),
            'fcmConfigured' => $fcmConfigured,
            'fbSyncConfigured' => $syncService->isConfigured(),
            'fbSyncOk' => (bool) $request->session()->get('qcumber_fb_sync_ok', false),
            'fbSyncNote' => (string) $request->session()->get('qcumber_fb_sync_note', ''),
            'fbSyncEmail' => (string) env('QCUMBER_FIREBASE_EMAIL', ''),
            'queryError' => $queryError,
        ]);
    }

    public function syncFirebase(Request $request, FirebaseUserSyncService $syncService)
    {
        $redirectTo = (string) $request->input('redirect_to', 'dashboard');
        $route = $redirectTo === 'system' ? 'admin.system' : 'dashboard';

        $ok = $syncService->sync($request, true);
        $note = (string) $request->session()->get('qcumber_fb_sync_note', '');

        if ($ok) {
            return redirect()->route($route)->with('flash_success', 'Data Web Admin berhasil disinkronkan dengan Cloud Firestore (' . $note . ').');
        }

        return redirect()->route($route)->with('flash_error', $note !== '' ? $note : 'Sinkronisasi Firestore belum aktif. Hubungkan akun Firebase terlebih dahulu.');
    }

    public function syncFirebaseBg(Request $request, FirebaseUserSyncService $syncService)
    {
        $ok = $syncService->sync($request, false);
        return response()->json([
            'ok' => $ok,
            'note' => (string) $request->session()->get('qcumber_fb_sync_note', ''),
        ]);
    }

    public function connectFirebase(Request $request, FirebaseUserSyncService $syncService)
    {
        $email = trim((string) $request->input('fb_email', ''));
        $password = (string) $request->input('fb_password', '');

        if ($email === '' || $password === '') {
            return redirect()->route('admin.system')->with('flash_error', 'Email dan password akun Firebase Qcumber wajib diisi.');
        }

        $idToken = $syncService->verifyEmailPassword($email, $password);
        if ($idToken === null) {
            return redirect()->route('admin.system')->with('flash_error', 'Login ke Firebase Auth gagal. Pastikan email dan kata sandi akun Qcumber Anda benar.');
        }

        $envPath = base_path('.env');
        if (is_file($envPath) && is_writable($envPath)) {
            $raw = (string) file_get_contents($envPath);
            $updates = [
                'QCUMBER_FIREBASE_PROJECT_ID' => 'qcumber-508fa',
                'QCUMBER_FIREBASE_API_KEY' => 'AIzaSyDd-0-Nsb417tSdBfk93cnP3cFHkYJKXq8',
                'QCUMBER_FIREBASE_EMAIL' => $email,
                'QCUMBER_FIREBASE_PASSWORD' => $password,
            ];

            foreach ($updates as $k => $v) {
                $safeVal = '"' . str_replace(['\\', '"', '$'], ['\\\\', '\\"', '\\$'], $v) . '"';
                $line = $k . '=' . $safeVal;
                if (preg_match('/^' . preg_quote($k, '/') . '=.*$/m', $raw)) {
                    $raw = (string) preg_replace('/^' . preg_quote($k, '/') . '=.*$/m', $line, $raw);
                } else {
                    $raw = rtrim($raw, "\r\n") . "\r\n" . $line . "\r\n";
                }
                putenv($k . '=' . $v);
                $_ENV[$k] = $v;
                $_SERVER[$k] = $v;
            }
            @file_put_contents($envPath, $raw);
        }

        $ok = $syncService->sync($request, true);
        if ($ok) {
            return redirect()->route('dashboard')->with('flash_success', 'Firebase berhasil terhubung! Seluruh data Web Admin sekarang sama persis dengan aplikasi Qcumber di HP.');
        }

        $note = (string) $request->session()->get('qcumber_fb_sync_note', '');
        return redirect()->route('admin.system')->with('flash_error', 'Terhubung ke Firebase Auth, namun sinkronisasi Firestore gagal: ' . $note);
    }

    private function buildAllTrendDatasets(): array
    {
        $dates = [];
        $rows = DB::select("
            SELECT 'users' AS tbl, DATE(created_at) AS d, COUNT(*) AS c FROM users WHERE created_at IS NOT NULL GROUP BY DATE(created_at)
            UNION ALL
            SELECT 'posts' AS tbl, DATE(created_at) AS d, COUNT(*) AS c FROM posts WHERE created_at IS NOT NULL GROUP BY DATE(created_at)
            UNION ALL
            SELECT 'comments' AS tbl, DATE(created_at) AS d, COUNT(*) AS c FROM comments WHERE created_at IS NOT NULL GROUP BY DATE(created_at)
            UNION ALL
            SELECT 'reports' AS tbl, DATE(created_at) AS d, COUNT(*) AS c FROM reports WHERE created_at IS NOT NULL GROUP BY DATE(created_at)
        ");

        foreach ($rows as $r) {
            if (!empty($r->d) && !empty($r->tbl)) {
                $dates[(string) $r->d][(string) $r->tbl] = (int) $r->c;
            }
        }

        $range7 = $this->buildTrendRangeFromMap(7, $dates);
        $range30 = $this->buildTrendRangeFromMap(30, $dates);

        if (empty($dates)) {
            $all = $range7;
        } else {
            ksort($dates);
            $labels = [];
            $usersSeries = [];
            $postsSeries = [];
            $interactionsSeries = [];
            $peak = 0;
            $peakLabel = '-';

            foreach ($dates as $d => $counts) {
                $ts = strtotime($d);
                $lbl = $ts ? date('d M', $ts) : $d;
                $labels[] = $lbl;
                $u = $counts['users'] ?? 0;
                $p = $counts['posts'] ?? 0;
                $c = ($counts['comments'] ?? 0) + ($counts['reports'] ?? 0);
                $usersSeries[] = $u;
                $postsSeries[] = $p;
                $interactionsSeries[] = $c;
                $sum = $u + $p + $c;
                if ($sum >= $peak) {
                    $peak = $sum;
                    $peakLabel = $lbl;
                }
            }

            $all = [
                'labels' => $labels,
                'users' => $usersSeries,
                'posts' => $postsSeries,
                'interactions' => $interactionsSeries,
                'peak' => $peak,
                'peakLabel' => $peakLabel,
            ];
        }

        return [
            '7d' => $range7,
            '30d' => $range30,
            'all' => $all,
        ];
    }

    private function buildTrendRangeFromMap(int $days, array $dates): array
    {
        $labels = [];
        $usersSeries = [];
        $postsSeries = [];
        $interactionsSeries = [];
        $peak = 0;
        $peakLabel = '-';

        for ($i = $days - 1; $i >= 0; $i--) {
            $ts = strtotime("-{$i} days");
            $dk = date('Y-m-d', $ts);
            $lbl = date('d M', $ts);
            $labels[] = $lbl;
            $u = $dates[$dk]['users'] ?? 0;
            $p = $dates[$dk]['posts'] ?? 0;
            $c = ($dates[$dk]['comments'] ?? 0) + ($dates[$dk]['reports'] ?? 0);
            $usersSeries[] = $u;
            $postsSeries[] = $p;
            $interactionsSeries[] = $c;
            $sum = $u + $p + $c;
            if ($sum >= $peak) {
                $peak = $sum;
                $peakLabel = $lbl;
            }
        }

        return [
            'labels' => $labels,
            'users' => $usersSeries,
            'posts' => $postsSeries,
            'interactions' => $interactionsSeries,
            'peak' => $peak,
            'peakLabel' => $peakLabel,
        ];
    }
}
