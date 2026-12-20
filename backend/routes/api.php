<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\CompanyController;
use App\Http\Controllers\Api\MasterController;
use App\Http\Controllers\Api\OrderController;
use App\Http\Controllers\Api\PaymentGatewayController;
use App\Http\Controllers\Api\ReportController;
use App\Http\Controllers\Api\SyncController;
use App\Http\Controllers\Api\TallyController;
use App\Http\Controllers\Api\VoucherController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    Route::get('/health', fn () => response()->json(['status' => 'ok', 'service' => 'JND Eazy Accounts API', 'time' => now()->toIso8601String()]));

    Route::post('/auth/register', [AuthController::class, 'register']);
    Route::post('/auth/login', [AuthController::class, 'login']);
    Route::post('/payments/webhook', [PaymentGatewayController::class, 'webhook']);
    Route::get('/currencies', [MasterController::class, 'currencies']);

    Route::middleware('auth:sanctum')->group(function () {
        Route::post('/auth/logout', [AuthController::class, 'logout']);
        Route::get('/auth/me', [AuthController::class, 'me']);
        Route::post('/auth/change-password', [AuthController::class, 'changePassword']);
        Route::post('/auth/set-pin', [AuthController::class, 'setPin']);
        Route::post('/auth/verify-pin', [AuthController::class, 'verifyPin']);
        Route::post('/auth/fcm-token', [AuthController::class, 'updateFcmToken']);

        // Companies (multi-company per user)
        Route::get('/companies', [CompanyController::class, 'index']);
        Route::post('/companies', [CompanyController::class, 'store']);

        // Payment gateway (user)
        Route::get('/payments/transactions', [PaymentGatewayController::class, 'myTransactions']);
        Route::post('/payments/create-order', [PaymentGatewayController::class, 'createOrder']);
        Route::post('/payments/verify', [PaymentGatewayController::class, 'verifyPayment']);

        // Company-scoped routes (strict tenant/company isolation)
        Route::middleware('company.context')->group(function () {
            Route::get('/company', [CompanyController::class, 'show']);
            Route::put('/company', [CompanyController::class, 'update']);
            Route::delete('/company', [CompanyController::class, 'destroy']);
            Route::post('/company/logo', [CompanyController::class, 'uploadLogo']);
            Route::get('/company/dashboard-stats', [CompanyController::class, 'dashboardStats']);
            Route::get('/company/users', [CompanyController::class, 'companyUsers']);
            Route::post('/company/users', [CompanyController::class, 'addCompanyUser']);
            Route::post('/company/backup-drive', [CompanyController::class, 'backupToDrive']);

            // High-speed 10-second Sync & Cloud Backup/Restore
            Route::get('/sync/bootstrap', [SyncController::class, 'bootstrap']);
            Route::post('/sync/push', [SyncController::class, 'push']);
            Route::post('/sync/restore', [SyncController::class, 'restore']);
            Route::get('/company/backups', [SyncController::class, 'listBackups']);
            Route::get('/company/backup/latest', [SyncController::class, 'latestBackup']);

            // Ledgers & Account Groups
            Route::get('/ledgers', [MasterController::class, 'ledgers']);
            Route::post('/ledgers', [MasterController::class, 'storeLedger']);
            Route::put('/ledgers/{id}', [MasterController::class, 'updateLedger']);
            Route::delete('/ledgers/{id}', [MasterController::class, 'destroyLedger']);

            // Units
            Route::get('/units', [MasterController::class, 'units']);
            Route::post('/units', [MasterController::class, 'storeUnit']);
            Route::put('/units/{id}', [MasterController::class, 'updateUnit']);
            Route::delete('/units/{id}', [MasterController::class, 'destroyUnit']);

            // Items & Item Groups
            Route::get('/items', [MasterController::class, 'items']);
            Route::post('/items', [MasterController::class, 'storeItem']);
            Route::put('/items/{id}', [MasterController::class, 'updateItem']);
            Route::delete('/items/{id}', [MasterController::class, 'destroyItem']);

            // Party-wise Price List
            Route::get('/price-list', [MasterController::class, 'priceList']);
            Route::post('/price-list', [MasterController::class, 'upsertPriceList']);
            Route::delete('/price-list/{id}', [MasterController::class, 'destroyPriceList']);

            // Boxes
            Route::get('/boxes', [MasterController::class, 'boxes']);
            Route::post('/boxes', [MasterController::class, 'storeBox']);
            Route::put('/boxes/{id}', [MasterController::class, 'updateBox']);
            Route::delete('/boxes/{id}', [MasterController::class, 'destroyBox']);

            // Barcoded Items
            Route::get('/barcoded-items', [MasterController::class, 'barcodedItems']);
            Route::post('/barcoded-items', [MasterController::class, 'storeBarcodedItem']);
            Route::post('/barcoded-items/import-excel', [MasterController::class, 'importBarcodedExcel']);
            Route::delete('/barcoded-items/{id}', [MasterController::class, 'destroyBarcodedItem']);

            // Configurations & Features
            Route::get('/configurations', [MasterController::class, 'configurations']);
            Route::post('/configurations', [MasterController::class, 'updateConfigurations']);

            // ToDos / Reminders
            Route::get('/todos', [MasterController::class, 'todos']);
            Route::post('/todos', [MasterController::class, 'storeTodo']);
            Route::put('/todos/{id}', [MasterController::class, 'updateTodo']);
            Route::delete('/todos/{id}', [MasterController::class, 'destroyTodo']);

            // Vouchers & Bhav & Attachments
            Route::get('/vouchers', [VoucherController::class, 'index']);
            Route::post('/vouchers', [VoucherController::class, 'store']);
            Route::get('/vouchers/{id}', [VoucherController::class, 'show']);
            Route::put('/vouchers/{id}', [VoucherController::class, 'update']);
            Route::delete('/vouchers/{id}', [VoucherController::class, 'destroy']);
            Route::post('/vouchers/{id}/freeze', [VoucherController::class, 'toggleFreeze']);
            Route::post('/vouchers/{id}/attachments', [VoucherController::class, 'uploadAttachment']);
            Route::delete('/attachments/{attachmentId}', [VoucherController::class, 'deleteAttachment']);
            Route::get('/vouchers/{id}/pdf', [VoucherController::class, 'exportPdf']);

            Route::get('/bhav', [VoucherController::class, 'bhavEntries']);
            Route::post('/bhav', [VoucherController::class, 'storeBhav']);
            Route::delete('/bhav/{id}', [VoucherController::class, 'destroyBhav']);

            // Orders & Vendor Orders
            Route::get('/orders', [OrderController::class, 'index']);
            Route::post('/orders', [OrderController::class, 'store']);
            Route::put('/orders/{id}', [OrderController::class, 'update']);
            Route::delete('/orders/{id}', [OrderController::class, 'destroy']);

            // AI Ledger Tally (PDF / Image OCR & Reconciliation)
            Route::get('/tally', [TallyController::class, 'index']);
            Route::post('/tally/analyze', [TallyController::class, 'analyze']);
            Route::get('/tally/{id}', [TallyController::class, 'show']);
            Route::put('/tally/{id}/retally', [TallyController::class, 'retally']);
            Route::delete('/tally/{id}', [TallyController::class, 'destroy']);

            // Reports
            Route::get('/reports/day-summary', [ReportController::class, 'daySummary']);
            Route::get('/reports/book/{bookType}', [ReportController::class, 'book']);
            Route::get('/reports/ledger/{ledgerId}', [ReportController::class, 'ledgerStatement']);
            Route::get('/reports/stock-register', [ReportController::class, 'stockRegister']);
            Route::get('/reports/bhav-book', [ReportController::class, 'bhavBook']);
            Route::get('/reports/gst', [ReportController::class, 'gst']);
            Route::get('/reports/barcoded-items', [ReportController::class, 'barcodedReport']);
            Route::get('/reports/export-pdf', [ReportController::class, 'exportPdf']);
        });
    });
});
