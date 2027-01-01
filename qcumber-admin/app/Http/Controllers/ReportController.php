<?php

namespace App\Http\Controllers;

use App\Services\FirebaseUserSyncService;
use App\Services\QcumberMediaService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Throwable;

class ReportController extends Controller
{
    public const ALLOWED_STATUSES = ['Pending', 'Diproses', 'Selesai'];

    public function index(Request $request, FirebaseUserSyncService $syncService)
    {
        $syncService->sync($request);
        $statusFilter = trim((string) $request->query('status', ''));
        if (!in_array($statusFilter, self::ALLOWED_STATUSES, true)) {
            $statusFilter = '';
        }

        $reports = [];
        $queryError = null;

        try {
            $query = DB::table('reports as r')
                ->leftJoin('users as u', 'r.user_uid', '=', 'u.uid')
                ->select([
                    'r.id',
                    'r.user_uid',
                    'u.name AS reporter_name',
                    'u.username AS reporter_username',
                    'r.category',
                    'r.description',
                    'r.status',
                    'r.created_at',
                ])
                ->orderByDesc('r.created_at');

            if ($statusFilter !== '') {
                $query->where('r.status', $statusFilter);
            }

            foreach ($query->get() as $row) {
                $status = (string) ($row->status ?? 'Pending');
                $badgeClass = match ($status) {
                    'Selesai' => 'text-bg-success',
                    'Diproses' => 'text-bg-primary',
                    default => 'text-bg-warning',
                };

                $reports[] = [
                    'id' => (int) $row->id,
                    'user_uid' => (string) ($row->user_uid ?? ''),
                    'reporter_name' => (string) ($row->reporter_name ?? ''),
                    'reporter_handle' => !empty($row->reporter_username)
                        ? '@' . ltrim((string) $row->reporter_username, '@')
                        : '',
                    'category' => (string) ($row->category ?: 'Umum'),
                    'description' => (string) ($row->description ?? '-'),
                    'status' => $status,
                    'badge_class' => $badgeClass,
                    'created_at_formatted' => QcumberMediaService::formatDatetime($row->created_at ?? null),
                ];
            }
        } catch (Throwable $e) {
            $queryError = 'Gagal memuat data laporan: ' . $e->getMessage();
        }

        return view('admin.reports', [
            'pageTitle' => 'Data Laporan Masalah',
            'activePage' => 'reports',
            'allowedStatuses' => self::ALLOWED_STATUSES,
            'statusFilter' => $statusFilter,
            'reports' => $reports,
            'queryError' => $queryError,
        ]);
    }

    public function updateStatus(Request $request, int $id)
    {
        $newStatus = trim((string) $request->input('status', ''));
        $currentFilter = trim((string) $request->input('current_filter', ''));

        $redirectParams = in_array($currentFilter, self::ALLOWED_STATUSES, true)
            ? ['status' => $currentFilter]
            : [];

        if ($id <= 0 || !in_array($newStatus, self::ALLOWED_STATUSES, true)) {
            return redirect()
                ->route('reports.index', $redirectParams)
                ->with('flash_error', 'Data pembaruan status tidak valid.');
        }

        try {
            DB::table('reports')->where('id', $id)->update(['status' => $newStatus]);

            return redirect()
                ->route('reports.index', $redirectParams)
                ->with('flash_success', 'Status laporan #' . $id . ' diubah menjadi "' . $newStatus . '".');
        } catch (Throwable $e) {
            return redirect()
                ->route('reports.index', $redirectParams)
                ->with('flash_error', 'Gagal memperbarui status laporan: ' . $e->getMessage());
        }
    }
}
