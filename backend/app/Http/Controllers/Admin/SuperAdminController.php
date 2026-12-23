<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\ApiCallLog;
use App\Models\Company;
use App\Models\Currency;
use App\Models\PaymentGatewayTransaction;
use App\Models\User;
use App\Models\Voucher;
use App\Services\GoogleDriveStorageService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Hash;

class SuperAdminController extends Controller
{
    public function loginForm()
    {
        if (Auth::check() && Auth::user()->is_super_admin) {
            return redirect()->route('admin.dashboard');
        }

        return view('admin.login');
    }

    public function loginSubmit(Request $request)
    {
        $creds = $request->validate([
            'email' => 'required|email',
            'password' => 'required|string',
        ]);

        if (Auth::attempt(['email' => strtolower($creds['email']), 'password' => $creds['password'], 'is_super_admin' => true, 'is_active' => true])) {
            $request->session()->regenerate();

            return redirect()->route('admin.dashboard');
        }

        return back()->withErrors(['email' => 'Invalid Super Admin credentials.']);
    }

    public function logout(Request $request)
    {
        Auth::logout();
        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return redirect()->route('admin.login');
    }

    public function dashboard(GoogleDriveStorageService $drive)
    {
        $stats = [
            'users' => User::where('is_super_admin', false)->count(),
            'companies' => Company::where('is_deleted', false)->count(),
            'vouchers' => Voucher::where('is_deleted', false)->count(),
            'api_calls_24h' => ApiCallLog::where('created_at', '>=', now()->subDay())->count(),
            'api_errors_24h' => ApiCallLog::where('created_at', '>=', now()->subDay())->where('status_code', '>=', 400)->count(),
            'revenue' => PaymentGatewayTransaction::where('status', 'captured')->sum('amount'),
            'drive_connected' => $drive->isConfigured(),
            'drive_folder_id' => config('services.google_drive.folder_id'),
        ];

        $recentLogs = ApiCallLog::orderByDesc('id')->limit(15)->get();

        return view('admin.dashboard', compact('stats', 'recentLogs'));
    }

    public function users(Request $request)
    {
        $query = User::withCount('companies')->where('is_super_admin', false);
        if ($search = $request->query('q')) {
            $query->where(function ($q) use ($search) {
                $q->where('name', 'ilike', "%{$search}%")->orWhere('email', 'ilike', "%{$search}%");
            });
        }
        $users = $query->orderByDesc('id')->paginate(25);

        return view('admin.users', compact('users'));
    }

    public function toggleUser(int $id)
    {
        $user = User::where('is_super_admin', false)->findOrFail($id);
        $user->update(['is_active' => ! $user->is_active]);

        return back()->with('status', 'User status updated.');
    }

    public function resetPassword(Request $request, int $id)
    {
        $request->validate(['password' => 'required|min:6']);
        $user = User::where('is_super_admin', false)->findOrFail($id);
        $user->update(['password' => Hash::make($request->input('password'))]);

        return back()->with('status', 'Password reset successfully.');
    }

    public function forceLogout(int $id)
    {
        $user = User::where('is_super_admin', false)->findOrFail($id);
        $user->tokens()->delete();

        return back()->with('status', 'All API tokens revoked.');
    }

    public function companies(Request $request)
    {
        $query = Company::with('owner')->where('is_deleted', false);
        if ($search = $request->query('q')) {
            $query->where('name', 'ilike', "%{$search}%");
        }
        $companies = $query->orderByDesc('id')->paginate(25);

        return view('admin.companies', compact('companies'));
    }

    public function companyData(int $id)
    {
        $company = Company::with(['owner', 'configurations'])->findOrFail($id);
        $ledgers = $company->ledgers()->where('is_deleted', false)->orderBy('name')->get();
        $items = $company->items()->where('is_deleted', false)->orderBy('name')->get();
        $vouchers = $company->vouchers()->with(['partyLedger', 'items'])->where('is_deleted', false)->orderByDesc('id')->limit(100)->get();

        return view('admin.company_detail', compact('company', 'ledgers', 'items', 'vouchers'));
    }

    public function snapshotToDrive(int $id, GoogleDriveStorageService $drive)
    {
        $company = Company::findOrFail($id);
        $payload = json_encode([
            'company' => $company->toArray(),
            'ledgers' => $company->ledgers()->get()->toArray(),
            'items' => $company->items()->get()->toArray(),
            'vouchers' => $company->vouchers()->with(['items', 'entries'])->get()->toArray(),
        ], JSON_PRETTY_PRINT);

        $res = $drive->uploadContent(
            "superadmin_snapshot_company_{$company->id}_".now()->format('Ymd_His').'.json',
            $payload,
            'application/json',
            "superadmin_snapshots/company_{$company->id}"
        );

        return back()->with('status', 'Snapshot uploaded via '.$res['storage']);
    }

    public function downloadBackup(int $id, \App\Http\Controllers\Api\SyncController $sync, GoogleDriveStorageService $drive)
    {
        $company = Company::findOrFail($id);
        $snap = $sync->createSnapshot($company, Auth::id(), $drive);
        $latest = \App\Models\CompanyBackup::findOrFail($snap['backup_id']);

        return response($latest->snapshot_json, 200, [
            'Content-Type' => 'application/json',
            'Content-Disposition' => 'attachment; filename="company_'.$company->id.'_backup.json"',
        ]);
    }

    public function apiLogs(Request $request)
    {
        $query = ApiCallLog::orderByDesc('id');
        if ($endpoint = $request->query('endpoint')) {
            $query->where('endpoint', 'ilike', "%{$endpoint}%");
        }
        if ($method = $request->query('method')) {
            $query->where('method', $method);
        }
        if ($status = $request->query('status')) {
            $query->where('status_code', (int) $status);
        }
        $logs = $query->paginate(40);

        return view('admin.api_logs', compact('logs'));
    }

    public function exportApiLogs()
    {
        $logs = ApiCallLog::orderByDesc('id')->limit(2000)->get();
        $csv = "ID,Time,Method,Endpoint,User,Company,Status,LatencyMs,IP\n";
        foreach ($logs as $l) {
            $csv .= "{$l->id},{$l->created_at},{$l->method},\"{$l->endpoint}\",{$l->user_id},{$l->company_id},{$l->status_code},{$l->latency_ms},{$l->ip_address}\n";
        }

        return response($csv, 200, [
            'Content-Type' => 'text/csv',
            'Content-Disposition' => 'attachment; filename="api_call_logs.csv"',
        ]);
    }

    public function payments(Request $request)
    {
        $query = PaymentGatewayTransaction::with(['user', 'company'])->orderByDesc('id');
        if ($status = $request->query('status')) {
            $query->where('status', $status);
        }
        $payments = $query->paginate(30);

        return view('admin.payments', compact('payments'));
    }

    public function exportPayments()
    {
        $rows = PaymentGatewayTransaction::orderByDesc('id')->get();
        $csv = "ID,User,Company,OrderID,PaymentID,Amount,Currency,Status,Method,CreatedAt\n";
        foreach ($rows as $r) {
            $csv .= "{$r->id},{$r->user_id},{$r->company_id},{$r->gateway_order_id},{$r->gateway_payment_id},{$r->amount},{$r->currency},{$r->status},{$r->method},{$r->created_at}\n";
        }

        return response($csv, 200, [
            'Content-Type' => 'text/csv',
            'Content-Disposition' => 'attachment; filename="payment_gateway_logs.csv"',
        ]);
    }

    public function currencies()
    {
        $currencies = Currency::orderBy('code')->get();

        return view('admin.currencies', compact('currencies'));
    }

    public function runMigrations()
    {
        \Illuminate\Support\Facades\Artisan::call('migrate', ['--force' => true]);
        $output = trim(\Illuminate\Support\Facades\Artisan::output());

        return response()->json(['status' => 'ok', 'output' => $output]);
    }
}
