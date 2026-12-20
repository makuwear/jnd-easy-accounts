<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Box;
use App\Models\Company;
use App\Models\CompanyUser;
use App\Models\Currency;
use App\Models\Item;
use App\Models\Ledger;
use App\Models\Order;
use App\Models\User;
use App\Models\Voucher;
use App\Services\CompanyBootstrapService;
use App\Services\GoogleDriveStorageService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class CompanyController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();
        $sharedCompanyIds = CompanyUser::where(function ($q) use ($user) {
            $q->where('user_id', $user->id)->orWhere('email', $user->email);
        })->where('is_active', true)->pluck('company_id');

        $query = Company::where('is_deleted', false)
            ->where(function ($q) use ($user, $sharedCompanyIds) {
                $q->where('user_id', $user->id)->orWhereIn('id', $sharedCompanyIds);
            });

        if ($search = $request->query('search')) {
            $query->where('name', 'ilike', "%{$search}%");
        }

        return response()->json(['companies' => $query->orderBy('name')->get()]);
    }

    public function store(Request $request, CompanyBootstrapService $bootstrap): JsonResponse
    {
        $data = $request->validate([
            'name' => 'required|string|max:160',
            'address' => 'nullable|string|max:255',
            'locality' => 'nullable|string|max:120',
            'city' => 'nullable|string|max:120',
            'state' => 'nullable|string|max:120',
            'contact_no' => 'nullable|string|max:40',
            'gstin_no' => 'nullable|string|max:30',
            'currency_code' => 'nullable|string|max:10',
            'currency_name' => 'nullable|string|max:100',
            'currency_symbol' => 'nullable|string|max:16',
            'decimal_precision' => 'nullable|integer|min:0|max:4',
            'currency2_code' => 'nullable|string|max:10',
            'currency2_symbol' => 'nullable|string|max:16',
            'currency3_code' => 'nullable|string|max:10',
            'currency3_symbol' => 'nullable|string|max:16',
            'currency_count' => 'nullable|integer|min:1|max:3',
            'mode' => 'nullable|string|in:Simple,Trading',
            'date_format' => 'nullable|string|max:30',
        ]);

        $currency = Currency::where('code', $data['currency_code'] ?? 'INR')->first();

        $company = Company::create([
            'user_id' => $request->user()->id,
            'name' => $data['name'],
            'address' => $data['address'] ?? null,
            'locality' => $data['locality'] ?? null,
            'city' => $data['city'] ?? null,
            'state' => $data['state'] ?? null,
            'contact_no' => $data['contact_no'] ?? null,
            'gstin_no' => $data['gstin_no'] ?? null,
            'currency_code' => $data['currency_code'] ?? ($currency?->code ?? 'INR'),
            'currency_name' => $data['currency_name'] ?? ($currency?->name ?? 'Indian Rupee'),
            'currency_symbol' => $data['currency_symbol'] ?? ($currency?->symbol ?? '₹'),
            'decimal_precision' => $data['decimal_precision'] ?? ($currency?->decimal_precision ?? 2),
            'currency2_code' => $data['currency2_code'] ?? null,
            'currency2_symbol' => $data['currency2_symbol'] ?? null,
            'currency3_code' => $data['currency3_code'] ?? null,
            'currency3_symbol' => $data['currency3_symbol'] ?? null,
            'currency_count' => $data['currency_count'] ?? 1,
            'mode' => $data['mode'] ?? 'Simple',
            'date_format' => $data['date_format'] ?? 'yyyy-MM-dd',
            'version' => '6.5.7',
            'is_online' => true,
        ]);

        $bootstrap->initializeCompany($company);

        return response()->json(['company' => $company], 201);
    }

    public function show(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');

        return response()->json(['company' => $company->load('configurations')]);
    }

    public function update(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');

        $data = $request->validate([
            'name' => 'sometimes|string|max:160',
            'address' => 'nullable|string|max:255',
            'locality' => 'nullable|string|max:120',
            'city' => 'nullable|string|max:120',
            'state' => 'nullable|string|max:120',
            'contact_no' => 'nullable|string|max:40',
            'gstin_no' => 'nullable|string|max:30',
            'currency_code' => 'nullable|string|max:10',
            'currency_name' => 'nullable|string|max:100',
            'currency_symbol' => 'nullable|string|max:16',
            'decimal_precision' => 'nullable|integer|min:0|max:4',
            'currency2_code' => 'nullable|string|max:10',
            'currency2_symbol' => 'nullable|string|max:16',
            'currency3_code' => 'nullable|string|max:10',
            'currency3_symbol' => 'nullable|string|max:16',
            'currency_count' => 'nullable|integer|min:1|max:3',
            'mode' => 'nullable|string|in:Simple,Trading',
            'date_format' => 'nullable|string|max:30',
        ]);

        $company->update($data);

        return response()->json(['company' => $company->fresh()]);
    }

    public function destroy(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $company->update(['is_deleted' => true]);

        return response()->json(['message' => 'Company deleted.']);
    }

    public function uploadLogo(Request $request, GoogleDriveStorageService $drive): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $request->validate(['logo' => 'required|file|mimes:png,jpg,jpeg,webp|max:4096']);
        $file = $request->file('logo');
        $res = $drive->uploadContent(
            "company_{$company->id}_logo.".$file->getClientOriginalExtension(),
            file_get_contents($file->getRealPath()),
            $file->getMimeType() ?: 'image/png',
            "company_{$company->id}/logos"
        );

        $company->update([
            'logo_drive_file_id' => $res['drive_file_id'],
            'logo_url' => $res['web_view_link'] ?? url("/api/v1/company/logo/{$company->id}"),
        ]);

        return response()->json(['company' => $company->fresh(), 'storage' => $res]);
    }

    public function dashboardStats(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');

        $accountGroupsCount = Ledger::where('company_id', $company->id)
            ->where('is_group', true)->where('is_deleted', false)
            ->where('name', '!=', 'Default')->count();
        $todaysVouchersCount = Voucher::where('company_id', $company->id)
            ->where('is_deleted', false)
            ->whereDate('voucher_date', today())->count();
        $itemGroupsCount = Item::where('company_id', $company->id)
            ->where('is_group', true)->where('is_deleted', false)->count();
        $boxCount = Box::where('company_id', $company->id)->where('is_deleted', false)->count();
        $ordersCount = Order::where('company_id', $company->id)->where('is_deleted', false)->count();

        return response()->json([
            'account_groups_count' => $accountGroupsCount,
            'todays_vouchers_count' => $todaysVouchersCount,
            'item_groups_count' => $itemGroupsCount,
            'box_count' => $boxCount,
            'orders_count' => $ordersCount,
        ]);
    }

    public function companyUsers(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');

        return response()->json([
            'users' => CompanyUser::where('company_id', $company->id)->where('is_active', true)->get(),
        ]);
    }

    public function addCompanyUser(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $data = $request->validate([
            'email' => 'required|email',
            'user_name' => 'nullable|string|max:120',
            'mobile_no' => 'nullable|string|max:30',
            'access_type' => 'required|in:Admin,Limited',
        ]);

        $linked = User::where('email', strtolower($data['email']))->first();
        $cu = CompanyUser::updateOrCreate(
            ['company_id' => $company->id, 'email' => strtolower($data['email'])],
            [
                'user_id' => $linked?->id,
                'user_name' => $data['user_name'] ?? $linked?->name ?? $data['email'],
                'mobile_no' => $data['mobile_no'] ?? null,
                'access_type' => $data['access_type'],
                'is_active' => true,
            ]
        );

        return response()->json(['company_user' => $cu], 201);
    }

    public function backupToDrive(Request $request, GoogleDriveStorageService $drive): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $snapshot = [
            'exported_at' => now()->toIso8601String(),
            'company' => $company->toArray(),
            'configurations' => $company->configurations()->get()->toArray(),
            'ledgers' => $company->ledgers()->where('is_deleted', false)->get()->toArray(),
            'items' => $company->items()->where('is_deleted', false)->get()->toArray(),
            'vouchers' => $company->vouchers()->with(['items', 'entries', 'bhavEntries', 'notes'])->where('is_deleted', false)->get()->toArray(),
        ];

        $fileName = sprintf('company_%d_backup_%s.json', $company->id, now()->format('Ymd_His'));
        $res = $drive->uploadContent(
            $fileName,
            json_encode($snapshot, JSON_PRETTY_PRINT),
            'application/json',
            "company_{$company->id}/backups"
        );

        return response()->json(['message' => 'Backup uploaded.', 'backup' => $res]);
    }
}
