<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\BarcodedItem;
use App\Models\Box;
use App\Models\Company;
use App\Models\Configuration;
use App\Models\Currency;
use App\Models\Item;
use App\Models\Ledger;
use App\Models\LedgerPriceList;
use App\Models\Todo;
use App\Models\Unit;
use App\Services\VoucherPostingService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class MasterController extends Controller
{
    public function currencies(Request $request): JsonResponse
    {
        $query = Currency::where('is_active', true);
        if ($search = $request->query('search')) {
            $query->where(function ($q) use ($search) {
                $q->where('code', 'ilike', "%{$search}%")
                    ->orWhere('name', 'ilike', "%{$search}%")
                    ->orWhere('country', 'ilike', "%{$search}%");
            });
        }

        return response()->json(['currencies' => $query->orderBy('code')->get()]);
    }

    // ---- Account Groups & Ledgers ----
    public function ledgers(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $query = Ledger::where('company_id', $company->id)->where('is_deleted', false);

        if ($request->has('is_group')) {
            $query->where('is_group', filter_var($request->query('is_group'), FILTER_VALIDATE_BOOLEAN));
        }
        if ($underId = $request->query('under_id')) {
            $query->where('under_id', $underId);
        }
        if ($search = $request->query('search')) {
            $query->where('name', 'ilike', "%{$search}%");
        }

        return response()->json(['ledgers' => $query->orderBy('is_system', 'desc')->orderBy('name')->get()]);
    }

    public function storeLedger(Request $request, VoucherPostingService $posting): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $data = $request->validate([
            'name' => 'required|string|max:160',
            'is_group' => 'boolean',
            'under_id' => 'nullable|integer',
            'locality' => 'nullable|string|max:120',
            'address' => 'nullable|string|max:255',
            'city' => 'nullable|string|max:120',
            'state' => 'nullable|string|max:120',
            'gstin_no' => 'nullable|string|max:30',
            'primary_mobile_no' => 'nullable|string|max:30',
            'credit_period' => 'nullable|string|max:30',
            'credit_limit_level1' => 'nullable|numeric',
            'credit_limit_level2' => 'nullable|numeric',
            'account_type' => 'nullable|string|in:Credit,Debit,',
            'opening_balance_currency1' => 'nullable|numeric',
            'opening_balance_currency2' => 'nullable|numeric',
            'opening_balance_currency3' => 'nullable|numeric',
        ]);

        $isGroup = (bool) ($data['is_group'] ?? false);
        $open1 = (float) ($data['opening_balance_currency1'] ?? 0);
        if (($data['account_type'] ?? '') === 'Debit' && $open1 > 0) {
            $open1 = -$open1;
        }

        $ledger = Ledger::create([
            'company_id' => $company->id,
            'name' => $data['name'],
            'under_id' => $data['under_id'] ?? 0,
            'is_group' => $isGroup,
            'is_ledger' => ! $isGroup,
            'is_system' => false,
            'locality' => $data['locality'] ?? null,
            'address' => $data['address'] ?? null,
            'city' => $data['city'] ?? null,
            'state' => $data['state'] ?? null,
            'gstin_no' => $data['gstin_no'] ?? null,
            'primary_mobile_no' => $data['primary_mobile_no'] ?? null,
            'credit_period' => $data['credit_period'] ?? null,
            'credit_limit_level1' => (float) ($data['credit_limit_level1'] ?? 0),
            'credit_limit_level2' => (float) ($data['credit_limit_level2'] ?? 0),
            'account_type' => $data['account_type'] ?? '',
            'opening_balance_currency1' => $open1,
            'opening_balance_currency2' => (float) ($data['opening_balance_currency2'] ?? 0),
            'opening_balance_currency3' => (float) ($data['opening_balance_currency3'] ?? 0),
            'current_balance_currency1' => $open1,
            'current_balance_currency2' => (float) ($data['opening_balance_currency2'] ?? 0),
            'current_balance_currency3' => (float) ($data['opening_balance_currency3'] ?? 0),
        ]);

        $posting->recalculateCompanyBalances($company);

        return response()->json(['ledger' => $ledger->fresh()], 201);
    }

    public function updateLedger(Request $request, int $id, VoucherPostingService $posting): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $ledger = Ledger::where('company_id', $company->id)->where('id', $id)->where('is_deleted', false)->firstOrFail();

        $data = $request->validate([
            'name' => 'sometimes|string|max:160',
            'under_id' => 'nullable|integer',
            'locality' => 'nullable|string|max:120',
            'address' => 'nullable|string|max:255',
            'city' => 'nullable|string|max:120',
            'state' => 'nullable|string|max:120',
            'gstin_no' => 'nullable|string|max:30',
            'primary_mobile_no' => 'nullable|string|max:30',
            'credit_period' => 'nullable|string|max:30',
            'credit_limit_level1' => 'nullable|numeric',
            'credit_limit_level2' => 'nullable|numeric',
            'account_type' => 'nullable|string|in:Credit,Debit,',
            'opening_balance_currency1' => 'nullable|numeric',
            'opening_balance_currency2' => 'nullable|numeric',
            'opening_balance_currency3' => 'nullable|numeric',
        ]);

        if (isset($data['opening_balance_currency1']) && ($data['account_type'] ?? $ledger->account_type) === 'Debit' && $data['opening_balance_currency1'] > 0) {
            $data['opening_balance_currency1'] = -$data['opening_balance_currency1'];
        }

        $ledger->update($data);
        $posting->recalculateCompanyBalances($company);

        return response()->json(['ledger' => $ledger->fresh()]);
    }

    public function destroyLedger(Request $request, int $id): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $ledger = Ledger::where('company_id', $company->id)->where('id', $id)->where('is_deleted', false)->firstOrFail();
        if ($ledger->is_system) {
            return response()->json(['message' => 'System ledger cannot be deleted.'], 422);
        }
        $ledger->update(['is_deleted' => true]);

        return response()->json(['message' => 'Deleted.']);
    }

    // ---- Units ----
    public function units(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');

        return response()->json([
            'units' => Unit::where('company_id', $company->id)->where('is_deleted', false)->orderBy('name')->get(),
        ]);
    }

    public function storeUnit(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $data = $request->validate([
            'name' => 'required|string|max:80',
            'short_name' => 'required|string|max:30',
            'unit_precision' => 'nullable|integer|min:0|max:6',
        ]);

        $unit = Unit::create([
            'company_id' => $company->id,
            'name' => $data['name'],
            'short_name' => $data['short_name'],
            'unit_precision' => $data['unit_precision'] ?? 3,
        ]);

        return response()->json(['unit' => $unit], 201);
    }

    public function updateUnit(Request $request, int $id): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $unit = Unit::where('company_id', $company->id)->where('id', $id)->where('is_deleted', false)->firstOrFail();
        $unit->update($request->validate([
            'name' => 'sometimes|string|max:80',
            'short_name' => 'sometimes|string|max:30',
            'unit_precision' => 'nullable|integer|min:0|max:6',
        ]));

        return response()->json(['unit' => $unit]);
    }

    public function destroyUnit(Request $request, int $id): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        Unit::where('company_id', $company->id)->where('id', $id)->update(['is_deleted' => true]);

        return response()->json(['message' => 'Unit deleted.']);
    }

    // ---- Items & Item Groups ----
    public function items(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $query = Item::where('company_id', $company->id)->where('is_deleted', false);

        if ($request->has('is_group')) {
            $query->where('is_group', filter_var($request->query('is_group'), FILTER_VALIDATE_BOOLEAN));
        }
        if ($underId = $request->query('under_id')) {
            $query->where('under_id', $underId);
        }
        if ($search = $request->query('search')) {
            $query->where('name', 'ilike', "%{$search}%");
        }

        return response()->json(['items' => $query->orderBy('name')->get()]);
    }

    public function storeItem(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $data = $request->validate([
            'name' => 'required|string|max:160',
            'is_group' => 'boolean',
            'under_id' => 'nullable|integer',
            'price_currency1' => 'nullable|numeric',
            'price_currency2' => 'nullable|numeric',
            'price_currency3' => 'nullable|numeric',
            'extra_charge_rate1' => 'nullable|numeric',
            'extra_charge_rate2' => 'nullable|numeric',
            'extra_charge_rate3' => 'nullable|numeric',
            'unit_id' => 'nullable|integer',
            'unit_display_name' => 'nullable|string|max:30',
            'hsn_sac_code' => 'nullable|string|max:30',
            'tax_rate' => 'nullable|numeric',
            'remark' => 'nullable|string',
            'gross_opening_stock' => 'nullable|numeric',
            'nett_opening_stock' => 'nullable|numeric',
        ]);

        $grossOpen = (float) ($data['gross_opening_stock'] ?? 0);
        $nettOpen = (float) ($data['nett_opening_stock'] ?? $grossOpen);

        $item = Item::create([
            'company_id' => $company->id,
            'name' => $data['name'],
            'is_group' => (bool) ($data['is_group'] ?? false),
            'under_id' => $data['under_id'] ?? 0,
            'price_currency1' => (float) ($data['price_currency1'] ?? 0),
            'price_currency2' => (float) ($data['price_currency2'] ?? 0),
            'price_currency3' => (float) ($data['price_currency3'] ?? 0),
            'extra_charge_rate1' => (float) ($data['extra_charge_rate1'] ?? 0),
            'extra_charge_rate2' => (float) ($data['extra_charge_rate2'] ?? 0),
            'extra_charge_rate3' => (float) ($data['extra_charge_rate3'] ?? 0),
            'unit_id' => $data['unit_id'] ?? null,
            'unit_display_name' => $data['unit_display_name'] ?? 'gm',
            'hsn_sac_code' => $data['hsn_sac_code'] ?? '71131910',
            'tax_rate' => (float) ($data['tax_rate'] ?? 3.0),
            'remark' => $data['remark'] ?? null,
            'gross_opening_stock' => $grossOpen,
            'nett_opening_stock' => $nettOpen,
            'gross_quantity' => $grossOpen,
            'nett_quantity' => $nettOpen,
        ]);

        return response()->json(['item' => $item], 201);
    }

    public function updateItem(Request $request, int $id, VoucherPostingService $posting): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $item = Item::where('company_id', $company->id)->where('id', $id)->where('is_deleted', false)->firstOrFail();
        $item->update($request->all());
        $posting->recalculateCompanyStock($company);

        return response()->json(['item' => $item->fresh()]);
    }

    public function destroyItem(Request $request, int $id): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        Item::where('company_id', $company->id)->where('id', $id)->update(['is_deleted' => true]);

        return response()->json(['message' => 'Item deleted.']);
    }

    // ---- Party-wise Price List ----
    public function priceList(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $query = LedgerPriceList::where('company_id', $company->id)->where('is_deleted', false);
        if ($ledgerId = $request->query('ledger_id')) {
            $query->where('ledger_id', $ledgerId);
        }
        if ($itemId = $request->query('item_id')) {
            $query->where('item_id', $itemId);
        }

        return response()->json(['price_list' => $query->get()]);
    }

    public function upsertPriceList(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $data = $request->validate([
            'ledger_id' => 'required|integer',
            'item_id' => 'required|integer',
            'price_currency1' => 'nullable|numeric',
            'price_currency2' => 'nullable|numeric',
            'price_currency3' => 'nullable|numeric',
            'extra_charge_rate1' => 'nullable|numeric',
            'extra_charge_rate2' => 'nullable|numeric',
            'extra_charge_rate3' => 'nullable|numeric',
            'unit_display_name' => 'nullable|string|max:30',
            'remark' => 'nullable|string',
        ]);

        $entry = LedgerPriceList::updateOrCreate(
            ['company_id' => $company->id, 'ledger_id' => $data['ledger_id'], 'item_id' => $data['item_id']],
            [
                'price_currency1' => (float) ($data['price_currency1'] ?? 0),
                'price_currency2' => (float) ($data['price_currency2'] ?? 0),
                'price_currency3' => (float) ($data['price_currency3'] ?? 0),
                'extra_charge_rate1' => (float) ($data['extra_charge_rate1'] ?? 0),
                'extra_charge_rate2' => (float) ($data['extra_charge_rate2'] ?? 0),
                'extra_charge_rate3' => (float) ($data['extra_charge_rate3'] ?? 0),
                'unit_display_name' => $data['unit_display_name'] ?? null,
                'remark' => $data['remark'] ?? null,
                'is_deleted' => false,
            ]
        );

        return response()->json(['price_entry' => $entry]);
    }

    public function destroyPriceList(Request $request, int $id): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        LedgerPriceList::where('company_id', $company->id)->where('id', $id)->update(['is_deleted' => true]);

        return response()->json(['message' => 'Price entry deleted.']);
    }

    // ---- Boxes ----
    public function boxes(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');

        return response()->json([
            'boxes' => Box::where('company_id', $company->id)->where('is_deleted', false)->orderBy('box_name')->get(),
        ]);
    }

    public function storeBox(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $data = $request->validate([
            'box_name' => 'required|string|max:120',
            'gross_wt' => 'nullable|numeric',
            'details' => 'nullable|string',
        ]);
        $box = Box::create([
            'company_id' => $company->id,
            'box_name' => $data['box_name'],
            'gross_wt' => (float) ($data['gross_wt'] ?? 0),
            'details' => $data['details'] ?? null,
        ]);

        return response()->json(['box' => $box], 201);
    }

    public function updateBox(Request $request, int $id): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $box = Box::where('company_id', $company->id)->where('id', $id)->where('is_deleted', false)->firstOrFail();
        $box->update($request->only(['box_name', 'gross_wt', 'details']));

        return response()->json(['box' => $box]);
    }

    public function destroyBox(Request $request, int $id): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        Box::where('company_id', $company->id)->where('id', $id)->update(['is_deleted' => true]);

        return response()->json(['message' => 'Box deleted.']);
    }

    // ---- Barcoded Items + Excel Import ----
    public function barcodedItems(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $query = BarcodedItem::where('company_id', $company->id)->where('is_deleted', false);
        if ($code = $request->query('product_code')) {
            $query->where('product_code', 'ilike', "%{$code}%");
        }
        if ($request->has('is_sale')) {
            $query->where('is_sale', filter_var($request->query('is_sale'), FILTER_VALIDATE_BOOLEAN));
        }

        return response()->json(['barcoded_items' => $query->orderByDesc('id')->get()]);
    }

    public function storeBarcodedItem(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $data = $request->validate([
            'box_number' => 'nullable|string|max:60',
            'category_name' => 'nullable|string|max:120',
            'product_name' => 'required|string|max:160',
            'product_code' => 'required|string|max:100',
            'ring_size' => 'nullable|integer',
            'gross_wt' => 'nullable|numeric',
            'stone_wt' => 'nullable|numeric',
            'stone_pcs' => 'nullable|integer',
            'net_wt' => 'nullable|numeric',
            'sr_no' => 'nullable|integer',
        ]);

        $gross = (float) ($data['gross_wt'] ?? 0);
        $stone = (float) ($data['stone_wt'] ?? 0);
        $net = isset($data['net_wt']) ? (float) $data['net_wt'] : max(0, $gross - $stone);

        $item = BarcodedItem::create([
            'company_id' => $company->id,
            'box_number' => $data['box_number'] ?? null,
            'category_name' => $data['category_name'] ?? null,
            'product_name' => $data['product_name'],
            'product_code' => $data['product_code'],
            'ring_size' => (int) ($data['ring_size'] ?? 0),
            'gross_wt' => $gross,
            'stone_wt' => $stone,
            'stone_pcs' => (int) ($data['stone_pcs'] ?? 0),
            'net_wt' => $net,
            'sr_no' => (int) ($data['sr_no'] ?? 0),
            'purchase_date' => now(),
            'is_sale' => false,
        ]);

        return response()->json(['barcoded_item' => $item], 201);
    }

    public function importBarcodedExcel(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $request->validate(['rows' => 'required|array']);
        $created = 0;
        foreach ($request->input('rows', []) as $row) {
            if (empty($row['product_code']) && empty($row['product_name'])) {
                continue;
            }
            $gross = (float) ($row['gross_wt'] ?? 0);
            $stone = (float) ($row['stone_wt'] ?? 0);
            BarcodedItem::create([
                'company_id' => $company->id,
                'box_number' => $row['box_number'] ?? null,
                'category_name' => $row['category_name'] ?? null,
                'product_name' => $row['product_name'] ?? $row['product_code'],
                'product_code' => (string) ($row['product_code'] ?? uniqid('BC')),
                'ring_size' => (int) ($row['ring_size'] ?? 0),
                'gross_wt' => $gross,
                'stone_wt' => $stone,
                'stone_pcs' => (int) ($row['stone_pcs'] ?? 0),
                'net_wt' => isset($row['net_wt']) ? (float) $row['net_wt'] : max(0, $gross - $stone),
                'sr_no' => (int) ($row['sr_no'] ?? 0),
                'purchase_date' => now(),
                'is_sale' => false,
            ]);
            $created++;
        }

        return response()->json(['imported_count' => $created]);
    }

    public function destroyBarcodedItem(Request $request, int $id): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        BarcodedItem::where('company_id', $company->id)->where('id', $id)->update(['is_deleted' => true]);

        return response()->json(['message' => 'Barcoded item deleted.']);
    }

    // ---- Configurations & Features ----
    public function configurations(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');

        return response()->json([
            'configurations' => Configuration::where('company_id', $company->id)->get(),
        ]);
    }

    public function updateConfigurations(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $items = $request->validate(['settings' => 'required|array'])['settings'];

        foreach ($items as $name => $value) {
            Configuration::updateOrCreate(
                ['company_id' => $company->id, 'name' => (string) $name],
                ['value' => (string) $value]
            );
        }

        return response()->json([
            'configurations' => Configuration::where('company_id', $company->id)->get(),
        ]);
    }

    // ---- ToDo / Reminders ----
    public function todos(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $query = Todo::with('ledger')->where('company_id', $company->id)->where('is_deleted', false);
        if ($ledgerId = $request->query('ledger_id')) {
            $query->where('ledger_id', $ledgerId);
        }

        return response()->json(['todos' => $query->orderBy('todo_date')->get()]);
    }

    public function storeTodo(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $data = $request->validate([
            'ledger_id' => 'nullable|integer',
            'todo_date' => 'required|date',
            'details' => 'required|string',
            'recurring_type' => 'nullable|string|max:30',
        ]);

        $todo = Todo::create([
            'company_id' => $company->id,
            'ledger_id' => $data['ledger_id'] ?? null,
            'todo_date' => $data['todo_date'],
            'details' => $data['details'],
            'recurring_type' => $data['recurring_type'] ?? null,
        ]);

        return response()->json(['todo' => $todo->load('ledger')], 201);
    }

    public function updateTodo(Request $request, int $id): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $todo = Todo::where('company_id', $company->id)->where('id', $id)->where('is_deleted', false)->firstOrFail();
        $todo->update($request->only(['todo_date', 'details', 'is_completed', 'recurring_type']));

        return response()->json(['todo' => $todo->load('ledger')]);
    }

    public function destroyTodo(Request $request, int $id): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        Todo::where('company_id', $company->id)->where('id', $id)->update(['is_deleted' => true]);

        return response()->json(['message' => 'ToDo deleted.']);
    }
}
