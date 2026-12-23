<?php

use App\Http\Controllers\Admin\SuperAdminController;
use Illuminate\Support\Facades\Route;

Route::get('/', fn () => redirect()->route('admin.dashboard'));
Route::get('/login', fn () => redirect()->route('admin.login'))->name('login');

Route::prefix('admin')->name('admin.')->group(function () {
    Route::get('/login', [SuperAdminController::class, 'loginForm'])->name('login');
    Route::post('/login', [SuperAdminController::class, 'loginSubmit'])->name('login.submit');
    Route::post('/logout', [SuperAdminController::class, 'logout'])->name('logout');

    Route::middleware(['auth', 'super_admin'])->group(function () {
        Route::get('/', [SuperAdminController::class, 'dashboard'])->name('dashboard');
        Route::get('/users', [SuperAdminController::class, 'users'])->name('users');
        Route::post('/users/{id}/toggle', [SuperAdminController::class, 'toggleUser'])->name('users.toggle');
        Route::post('/users/{id}/reset-password', [SuperAdminController::class, 'resetPassword'])->name('users.reset_password');
        Route::post('/users/{id}/force-logout', [SuperAdminController::class, 'forceLogout'])->name('users.force_logout');
        Route::get('/companies', [SuperAdminController::class, 'companies'])->name('companies');
        Route::get('/companies/{id}', [SuperAdminController::class, 'companyData'])->name('companies.show');
        Route::post('/companies/{id}/drive-snapshot', [SuperAdminController::class, 'snapshotToDrive'])->name('companies.snapshot');
        Route::get('/companies/{id}/download-backup', [SuperAdminController::class, 'downloadBackup'])->name('companies.download_backup');
        Route::get('/api-logs', [SuperAdminController::class, 'apiLogs'])->name('api_logs');
        Route::get('/api-logs/export', [SuperAdminController::class, 'exportApiLogs'])->name('api_logs.export');
        Route::get('/payments', [SuperAdminController::class, 'payments'])->name('payments');
        Route::get('/payments/export', [SuperAdminController::class, 'exportPayments'])->name('payments.export');
        Route::get('/currencies', [SuperAdminController::class, 'currencies'])->name('currencies');
        Route::post('/run-migrations', [SuperAdminController::class, 'runMigrations'])->name('migrations.run');
    });
});
