<?php

namespace App\Http\Controllers;

use App\Services\FirebaseUserSyncService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Throwable;

class DashboardController extends Controller
{
    public function index(Request $request, FirebaseUserSyncService $syncService)
    {
        $syncService->sync($request);

        $totalUsers = 0;
        $totalPosts = 0;
        $totalLikes = 0;
        $totalComments = 0;
        $totalReports = 0;
        $pendingReports = 0;
        $queryError = null;

        try {
            $totalUsers = (int) DB::table('users')->count();
            $totalPosts = (int) DB::table('posts')->count();
            $totalLikes = (int) DB::table('likes')->count();
            $totalComments = (int) DB::table('comments')->count();
            $totalReports = (int) DB::table('reports')->count();
            $pendingReports = (int) DB::table('reports')->where('status', 'Pending')->count();
        } catch (Throwable $e) {
            $queryError = 'Sebagian tabel belum tersedia di database "' . config('database.connections.mysql.database') . '": ' . $e->getMessage();
        }

        return view('admin.dashboard', [
            'pageTitle' => 'Dashboard Ringkasan',
            'activePage' => 'dashboard',
            'totalUsers' => $totalUsers,
            'totalPosts' => $totalPosts,
            'totalLikes' => $totalLikes,
            'totalComments' => $totalComments,
            'totalInteraksi' => $totalLikes + $totalComments,
            'totalReports' => $totalReports,
            'pendingReports' => $pendingReports,
            'queryError' => $queryError,
        ]);
    }
}
