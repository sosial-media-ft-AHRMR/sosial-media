<?php

use App\Http\Controllers\AuthController;
use App\Http\Controllers\DashboardController;
use App\Http\Controllers\MediaController;
use App\Http\Controllers\NotificationController;
use App\Http\Controllers\PostController;
use App\Http\Controllers\ReportController;
use App\Http\Controllers\UserController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| Web Routes - Qcumber Web Admin (Laravel 9)
|--------------------------------------------------------------------------
*/

Route::get('/login', [AuthController::class, 'showLogin'])->name('login');
Route::post('/login', [AuthController::class, 'login'])->name('login.submit');
Route::match(['GET', 'POST'], '/logout', [AuthController::class, 'logout'])->name('logout');

Route::middleware('admin.auth')->group(function () {
    Route::get('/', [DashboardController::class, 'index'])->name('dashboard');
    Route::get('/search', [DashboardController::class, 'search'])->name('admin.search');
    Route::get('/system-status', [DashboardController::class, 'systemStatus'])->name('admin.system');
    Route::post('/sync-firebase', [DashboardController::class, 'syncFirebase'])->name('admin.syncFirebase');
    Route::post('/sync-firebase-bg', [DashboardController::class, 'syncFirebaseBg'])->name('admin.syncFirebaseBg');
    Route::post('/system-status/firebase-connect', [DashboardController::class, 'connectFirebase'])->name('admin.connectFirebase');

    Route::get('/users', [UserController::class, 'index'])->name('users.index');

    Route::get('/posts', [PostController::class, 'index'])->name('posts.index');
    Route::delete('/posts/{id}', [PostController::class, 'destroy'])->name('posts.destroy');
    Route::get('/stories', [PostController::class, 'stories'])->name('stories.index');
    Route::delete('/stories/{id}', [PostController::class, 'destroyStory'])->name('stories.destroy');

    Route::get('/reports', [ReportController::class, 'index'])->name('reports.index');
    Route::post('/reports/{id}/status', [ReportController::class, 'updateStatus'])->name('reports.updateStatus');

    Route::get('/notifications', [NotificationController::class, 'index'])->name('notifications.index');
    Route::get('/notifications/open', [NotificationController::class, 'open'])->name('notifications.open');
    Route::post('/notifications/read', [NotificationController::class, 'markRead'])->name('notifications.markRead');
    Route::post('/push-broadcast', [NotificationController::class, 'broadcast'])->name('notifications.broadcast');

    Route::get('/media/{type}/{id}', [MediaController::class, 'show'])
        ->whereIn('type', ['user', 'post', 'story'])
        ->name('admin.media');
});

// Pengalihan kompatibilitas jika ada link lama berakhiran .php
Route::get('/login.php', fn () => redirect()->route('login'));
Route::get('/logout.php', fn () => redirect()->route('logout'));
Route::get('/users.php', fn () => redirect()->route('users.index'));
Route::get('/posts.php', fn () => redirect()->route('posts.index'));
Route::get('/reports.php', fn () => redirect()->route('reports.index'));
Route::get('/notifications.php', fn () => redirect()->route('notifications.index'));
