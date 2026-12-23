<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\BarcodedItem;
use App\Models\BarcodedItemVoucherLink;
use App\Models\BhavEntry;
use App\Models\Box;
use App\Models\Company;
use App\Models\CompanyBackup;
use App\Models\Configuration;
use App\Models\Item;
use App\Models\Ledger;
use App\Models\LedgerPriceList;
use App\Models\Note;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Todo;
use App\Models\Unit;
use App\Models\Voucher;
use App\Models\VoucherBox;
use App\Models\VoucherEntry;
use App\Models\VoucherItem;
use App\Services\GoogleDriveStorageService;
use App\Services\VoucherPostingService;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class SyncController extends Controller
{
    public function bootstrap(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');

        if ($sinceRaw = $request->query('since')) {
            try {
                $since = Carbon::parse($sinceRaw);
                $latestChange = $this->latestCompanyUpdatedAt($company);
                if ($latestChange !== null && $latestChange->lte($since)) {
                    return response()->json([
                        'unchanged' => true,
                        'server_time' => now()->toIso8601String(),
                    ]);
                }
            } catch (\Throwable) {
                // Ignore invalid since timestamp and fall through to full bootstrap
            }
        }

        return response()->json($this->buildSnapshotArray($company, true));
    }

    private function latestCompanyUpdatedAt(Company $company): ?Carbon
    {
        $row = DB::selectOne("
            SELECT GREATEST(
                COALESCE((SELECT updated_at FROM companies WHERE id = ?), '1970-01-01'::timestamptz),
                COALESCE((SELECT MAX(updated_at) FROM configurations WHERE company_id = ?), '1970-01-01'::timestamptz),
                COALESCE((SELECT MAX(updated_at) FROM ledgers WHERE company_id = ?), '1970-01-01'::timestamptz),
                COALESCE((SELECT MAX(updated_at) FROM units WHERE company_id = ?), '1970-01-01'::timestamptz),
                COALESCE((SELECT MAX(updated_at) FROM items WHERE company_id = ?), '1970-01-01'::timestamptz),
                COALESCE((SELECT MAX(updated_at) FROM ledger_price_lists WHERE company_id = ?), '1970-01-01'::timestamptz),
                COALESCE((SELECT MAX(updated_at) FROM boxes WHERE company_id = ?), '1970-01-01'::timestamptz),
                COALESCE((SELECT MAX(updated_at) FROM barcoded_items WHERE company_id = ?), '1970-01-01'::timestamptz),
                COALESCE((SELECT MAX(updated_at) FROM orders WHERE company_id = ?), '1970-01-01'::timestamptz),
                COALESCE((SELECT MAX(updated_at) FROM todos WHERE company_id = ?), '1970-01-01'::timestamptz),
                COALESCE((SELECT MAX(updated_at) FROM vouchers WHERE company_id = ?), '1970-01-01'::timestamptz),
                COALESCE((SELECT MAX(updated_at) FROM bhav_entries WHERE company_id = ?), '1970-01-01'::timestamptz)
            ) AS max_updated
        ", array_fill(0, 12, $company->id));

        return ($row && $row->max_updated) ? Carbon::parse($row->max_updated) : null;
    }

    public function push(Request $request, VoucherPostingService $posting, GoogleDriveStorageService $drive): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $ops = $request->validate([
            'operations' => 'required|array',
            'create_snapshot' => 'nullable|boolean',
        ])['operations'];

        $idMap = [
            'ledger' => [],
            'item' => [],
            'unit' => [],
            'price_list' => [],
            'box' => [],
            'barcoded_item' => [],
            'order' => [],
            'todo' => [],
            'voucher' => [],
        ];

        $resolveId = function (string $entity, $rawId) use (&$idMap) {
            if ($rawId === null || $rawId === '') {
                return null;
            }
            $key = (string) $rawId;
            if (isset($idMap[$entity][$key])) {
                return $idMap[$entity][$key];
            }

            return (int) $rawId;
        };

        $applied = 0;

        DB::transaction(function () use ($company, $ops, &$idMap, $resolveId, $posting, &$applied) {
            foreach ($ops as $op) {
                $entity = (string) ($op['entity'] ?? '');
                $action = (string) ($op['action'] ?? '');
                $localId = $op['local_id'] ?? null;
                $data = (array) ($op['payload'] ?? []);
                $rawRemote = $op['remote_id'] ?? null;
                $mappedFromLocal = ($localId !== null && isset($idMap[$entity][(string) $localId]))
                    ? $idMap[$entity][(string) $localId]
                    : null;
                $resolvedRemote = $resolveId($entity, $rawRemote ?? $mappedFromLocal);

                if ($entity === 'ledger') {
                    if ($action === 'upsert') {
                        $open1 = (float) ($data['opening_balance_currency1'] ?? 0);
                        if (($data['account_type'] ?? '') === 'Debit' && $open1 > 0) {
                            $open1 = -$open1;
                        }
                        $attrs = [
                            'company_id' => $company->id,
                            'name' => $data['name'] ?? 'Account',
                            'under_id' => $resolveId('ledger', $data['under_id'] ?? 0) ?? 0,
                            'is_group' => (bool) ($data['is_group'] ?? false),
                            'is_ledger' => ! (bool) ($data['is_group'] ?? false),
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
                        ];
                        if ($resolvedRemote && $resolvedRemote > 0) {
                            Ledger::where('company_id', $company->id)->where('id', $resolvedRemote)->update($attrs);
                            if ($localId !== null) {
                                $idMap['ledger'][(string) $localId] = $resolvedRemote;
                            }
                        } else {
                            $attrs['current_balance_currency1'] = $open1;
                            $attrs['current_balance_currency2'] = (float) ($data['opening_balance_currency2'] ?? 0);
                            $attrs['current_balance_currency3'] = (float) ($data['opening_balance_currency3'] ?? 0);
                            $created = Ledger::create($attrs);
                            if ($localId !== null) {
                                $idMap['ledger'][(string) $localId] = $created->id;
                            }
                        }
                    } elseif ($action === 'delete') {
                        $delId = $resolveId('ledger', $rawRemote ?? $localId);
                        if ($delId && $delId > 0) {
                            Ledger::where('company_id', $company->id)->where('id', $delId)->where('is_system', false)->update(['is_deleted' => true]);
                        }
                    }
                    $applied++;
                } elseif ($entity === 'item') {
                    if ($action === 'upsert') {
                        $grossOpen = (float) ($data['gross_opening_stock'] ?? 0);
                        $nettOpen = (float) ($data['nett_opening_stock'] ?? $grossOpen);
                        $attrs = [
                            'company_id' => $company->id,
                            'name' => $data['name'] ?? 'Item',
                            'is_group' => (bool) ($data['is_group'] ?? false),
                            'under_id' => $resolveId('item', $data['under_id'] ?? 0) ?? 0,
                            'price_currency1' => (float) ($data['price_currency1'] ?? 0),
                            'price_currency2' => (float) ($data['price_currency2'] ?? 0),
                            'price_currency3' => (float) ($data['price_currency3'] ?? 0),
                            'extra_charge_rate1' => (float) ($data['extra_charge_rate1'] ?? 0),
                            'extra_charge_rate2' => (float) ($data['extra_charge_rate2'] ?? 0),
                            'extra_charge_rate3' => (float) ($data['extra_charge_rate3'] ?? 0),
                            'unit_display_name' => $data['unit_display_name'] ?? 'gm',
                            'hsn_sac_code' => $data['hsn_sac_code'] ?? '71131910',
                            'tax_rate' => (float) ($data['tax_rate'] ?? 3.0),
                            'remark' => $data['remark'] ?? null,
                            'gross_opening_stock' => $grossOpen,
                            'nett_opening_stock' => $nettOpen,
                        ];
                        if ($resolvedRemote && $resolvedRemote > 0) {
                            Item::where('company_id', $company->id)->where('id', $resolvedRemote)->update($attrs);
                            if ($localId !== null) {
                                $idMap['item'][(string) $localId] = $resolvedRemote;
                            }
                        } else {
                            $attrs['gross_quantity'] = $grossOpen;
                            $attrs['nett_quantity'] = $nettOpen;
                            $created = Item::create($attrs);
                            if ($localId !== null) {
                                $idMap['item'][(string) $localId] = $created->id;
                            }
                        }
                    } elseif ($action === 'delete') {
                        $delId = $resolveId('item', $rawRemote ?? $localId);
                        if ($delId && $delId > 0) {
                            Item::where('company_id', $company->id)->where('id', $delId)->update(['is_deleted' => true]);
                        }
                    }
                    $applied++;
                } elseif ($entity === 'price_list') {
                    if ($action === 'upsert') {
                        $ledgerId = $resolveId('ledger', $data['ledger_id'] ?? null);
                        $itemId = $resolveId('item', $data['item_id'] ?? null);
                        if ($ledgerId && $ledgerId > 0 && $itemId && $itemId > 0) {
                            $row = LedgerPriceList::updateOrCreate(
                                ['company_id' => $company->id, 'ledger_id' => $ledgerId, 'item_id' => $itemId],
                                [
                                    'price_currency1' => (float) ($data['price_currency1'] ?? 0),
                                    'extra_charge_rate1' => (float) ($data['extra_charge_rate1'] ?? 0),
                                    'unit_display_name' => $data['unit_display_name'] ?? 'gm',
                                    'is_deleted' => false,
                                ]
                            );
                            if ($localId !== null) {
                                $idMap['price_list'][(string) $localId] = $row->id;
                            }
                        }
                    } elseif ($action === 'delete') {
                        $delId = $resolveId('price_list', $rawRemote ?? $localId);
                        if ($delId && $delId > 0) {
                            LedgerPriceList::where('company_id', $company->id)->where('id', $delId)->update(['is_deleted' => true]);
                        }
                    }
                    $applied++;
                } elseif ($entity === 'unit') {
                    if ($action === 'upsert') {
                        $attrs = [
                            'company_id' => $company->id,
                            'name' => $data['name'] ?? 'Unit',
                            'short_name' => $data['short_name'] ?? 'u',
                            'unit_precision' => (int) ($data['unit_precision'] ?? 3),
                        ];
                        if ($resolvedRemote && $resolvedRemote > 0) {
                            Unit::where('company_id', $company->id)->where('id', $resolvedRemote)->update($attrs);
                            if ($localId !== null) {
                                $idMap['unit'][(string) $localId] = $resolvedRemote;
                            }
                        } else {
                            $created = Unit::create($attrs);
                            if ($localId !== null) {
                                $idMap['unit'][(string) $localId] = $created->id;
                            }
                        }
                    } elseif ($action === 'delete') {
                        $delId = $resolveId('unit', $rawRemote ?? $localId);
                        if ($delId && $delId > 0) {
                            Unit::where('company_id', $company->id)->where('id', $delId)->update(['is_deleted' => true]);
                        }
                    }
                    $applied++;
                } elseif ($entity === 'box') {
                    if ($action === 'upsert') {
                        $attrs = [
                            'company_id' => $company->id,
                            'box_name' => $data['box_name'] ?? 'Box',
                            'gross_wt' => (float) ($data['gross_wt'] ?? 0),
                            'details' => $data['details'] ?? null,
                        ];
                        if ($resolvedRemote && $resolvedRemote > 0) {
                            Box::where('company_id', $company->id)->where('id', $resolvedRemote)->update($attrs);
                            if ($localId !== null) {
                                $idMap['box'][(string) $localId] = $resolvedRemote;
                            }
                        } else {
                            $created = Box::create($attrs);
                            if ($localId !== null) {
                                $idMap['box'][(string) $localId] = $created->id;
                            }
                        }
                    } elseif ($action === 'delete') {
                        $delId = $resolveId('box', $rawRemote ?? $localId);
                        if ($delId && $delId > 0) {
                            Box::where('company_id', $company->id)->where('id', $delId)->update(['is_deleted' => true]);
                        }
                    }
                    $applied++;
                } elseif ($entity === 'barcoded_item') {
                    if ($action === 'upsert') {
                        $gross = (float) ($data['gross_wt'] ?? 0);
                        $stone = (float) ($data['stone_wt'] ?? 0);
                        $attrs = [
                            'company_id' => $company->id,
                            'box_number' => $data['box_number'] ?? null,
                            'category_name' => $data['category_name'] ?? null,
                            'product_name' => $data['product_name'] ?? 'Item',
                            'product_code' => $data['product_code'] ?? uniqid('BC'),
                            'gross_wt' => $gross,
                            'stone_wt' => $stone,
                            'net_wt' => isset($data['net_wt']) ? (float) $data['net_wt'] : max(0, $gross - $stone),
                        ];
                        if ($resolvedRemote && $resolvedRemote > 0) {
                            BarcodedItem::where('company_id', $company->id)->where('id', $resolvedRemote)->update($attrs);
                            if ($localId !== null) {
                                $idMap['barcoded_item'][(string) $localId] = $resolvedRemote;
                            }
                        } else {
                            $attrs['purchase_date'] = now();
                            $attrs['is_sale'] = (bool) ($data['is_sale'] ?? false);
                            $created = BarcodedItem::create($attrs);
                            if ($localId !== null) {
                                $idMap['barcoded_item'][(string) $localId] = $created->id;
                            }
                        }
                    } elseif ($action === 'delete') {
                        $delId = $resolveId('barcoded_item', $rawRemote ?? $localId);
                        if ($delId && $delId > 0) {
                            BarcodedItem::where('company_id', $company->id)->where('id', $delId)->update(['is_deleted' => true]);
                        }
                    }
                    $applied++;
                } elseif ($entity === 'order') {
                    if ($action === 'upsert') {
                        if ($resolvedRemote && $resolvedRemote > 0) {
                            Order::where('company_id', $company->id)->where('id', $resolvedRemote)->update([
                                'status' => $data['status'] ?? 'Pending',
                                'note' => $data['note'] ?? null,
                            ]);
                            if ($localId !== null) {
                                $idMap['order'][(string) $localId] = $resolvedRemote;
                            }
                        } else {
                            $order = Order::create([
                                'company_id' => $company->id,
                                'order_type' => $data['order_type'] ?? 'order',
                                'order_date' => $data['order_date'] ?? now(),
                                'due_date' => $data['due_date'] ?? null,
                                'party_ledger_id' => $resolveId('ledger', $data['party_ledger_id'] ?? null),
                                'note' => $data['note'] ?? null,
                                'status' => $data['status'] ?? 'Pending',
                            ]);
                            foreach (($data['items'] ?? []) as $row) {
                                OrderItem::create([
                                    'company_id' => $company->id,
                                    'order_id' => $order->id,
                                    'item_id' => $resolveId('item', $row['item_id'] ?? null),
                                    'item_name' => $row['item_name'] ?? 'Item',
                                    'quantity' => (float) ($row['quantity'] ?? 1),
                                    'unit_display_name' => $row['unit_display_name'] ?? 'pcs',
                                ]);
                            }
                            if ($localId !== null) {
                                $idMap['order'][(string) $localId] = $order->id;
                            }
                        }
                    } elseif ($action === 'delete') {
                        $delId = $resolveId('order', $rawRemote ?? $localId);
                        if ($delId && $delId > 0) {
                            Order::where('company_id', $company->id)->where('id', $delId)->update(['is_deleted' => true]);
                        }
                    }
                    $applied++;
                } elseif ($entity === 'todo') {
                    if ($action === 'upsert') {
                        if ($resolvedRemote && $resolvedRemote > 0) {
                            Todo::where('company_id', $company->id)->where('id', $resolvedRemote)->update([
                                'is_completed' => (bool) ($data['is_completed'] ?? false),
                                'details' => $data['details'] ?? '',
                            ]);
                            if ($localId !== null) {
                                $idMap['todo'][(string) $localId] = $resolvedRemote;
                            }
                        } else {
                            $created = Todo::create([
                                'company_id' => $company->id,
                                'todo_date' => $data['todo_date'] ?? now(),
                                'details' => $data['details'] ?? '',
                                'is_completed' => (bool) ($data['is_completed'] ?? false),
                            ]);
                            if ($localId !== null) {
                                $idMap['todo'][(string) $localId] = $created->id;
                            }
                        }
                    } elseif ($action === 'delete') {
                        $delId = $resolveId('todo', $rawRemote ?? $localId);
                        if ($delId && $delId > 0) {
                            Todo::where('company_id', $company->id)->where('id', $delId)->update(['is_deleted' => true]);
                        }
                    }
                    $applied++;
                } elseif ($entity === 'configuration') {
                    foreach (($data['settings'] ?? []) as $k => $v) {
                        Configuration::updateOrCreate(
                            ['company_id' => $company->id, 'name' => (string) $k],
                            ['value' => (string) $v]
                        );
                    }
                    $applied++;
                } elseif ($entity === 'voucher') {
                    if ($action === 'upsert') {
                        $data['party_ledger_id'] = $resolveId('ledger', $data['party_ledger_id'] ?? null);
                        if (isset($data['voucher_ledger_id'])) {
                            $data['voucher_ledger_id'] = $resolveId('ledger', $data['voucher_ledger_id']);
                        }
                        if (! empty($data['items']) && is_array($data['items'])) {
                            foreach ($data['items'] as &$it) {
                                if (isset($it['item_id'])) {
                                    $it['item_id'] = $resolveId('item', $it['item_id']);
                                }
                            }
                            unset($it);
                        }
                        if (! empty($data['box_ids']) && is_array($data['box_ids'])) {
                            foreach ($data['box_ids'] as &$bid) {
                                if (is_array($bid) && isset($bid['box_id'])) {
                                    $bid['box_id'] = $resolveId('box', $bid['box_id']);
                                } else {
                                    $bid = $resolveId('box', $bid);
                                }
                            }
                            unset($bid);
                        }
                        if (! empty($data['barcoded_item_ids']) && is_array($data['barcoded_item_ids'])) {
                            foreach ($data['barcoded_item_ids'] as &$bcId) {
                                $bcId = $resolveId('barcoded_item', $bcId);
                            }
                            unset($bcId);
                        }
                        $existing = ($resolvedRemote && $resolvedRemote > 0)
                            ? Voucher::where('company_id', $company->id)->where('id', $resolvedRemote)->where('is_deleted', false)->first()
                            : null;
                        if ($existing && $existing->is_freeze) {
                            if ($localId !== null) {
                                $idMap['voucher'][(string) $localId] = $existing->id;
                            }
                        } else {
                            $saved = $posting->saveVoucher($company, $data, $existing);
                            if ($localId !== null) {
                                $idMap['voucher'][(string) $localId] = $saved->id;
                            }
                        }
                    } elseif ($action === 'delete') {
                        $delId = $resolveId('voucher', $rawRemote ?? $localId);
                        if ($delId && $delId > 0) {
                            $v = Voucher::where('company_id', $company->id)->where('id', $delId)->where('is_deleted', false)->first();
                            if ($v && ! $v->is_freeze) {
                                $posting->deleteVoucher($company, $v);
                            }
                        }
                    } elseif ($action === 'freeze') {
                        $freezeId = $resolveId('voucher', $rawRemote ?? $localId);
                        if ($freezeId && $freezeId > 0) {
                            $v = Voucher::where('company_id', $company->id)->where('id', $freezeId)->first();
                            if ($v) {
                                $next = ! $v->is_freeze;
                                $v->update(['is_freeze' => $next, 'freeze_date' => $next ? now() : null, 'freeze_in' => $next ? 'Manual' : null]);
                            }
                        }
                    }
                    $applied++;
                }
            }

            $posting->recalculateCompanyBalances($company);
            $posting->recalculateCompanyStock($company);
        });

        $backupInfo = null;
        if ($applied > 0 || $request->boolean('create_snapshot', false)) {
            $backupInfo = $this->createSnapshot($company, $request->user()->id, $drive);
        }

        return response()->json([
            'applied' => $applied,
            'id_map' => $idMap,
            'backup' => $backupInfo,
            'server_time' => now()->toIso8601String(),
        ]);
    }

    public function restore(Request $request, VoucherPostingService $posting, GoogleDriveStorageService $drive): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $snap = null;

        if ($backupId = $request->input('backup_id')) {
            $backup = CompanyBackup::where('company_id', $company->id)->where('id', $backupId)->firstOrFail();
            $snap = json_decode($backup->snapshot_json, true);
        } elseif ($request->has('snapshot')) {
            $snap = $request->input('snapshot');
        } else {
            $latest = CompanyBackup::where('company_id', $company->id)->orderByDesc('id')->first();
            if ($latest) {
                $snap = json_decode($latest->snapshot_json, true);
            }
        }

        if (! is_array($snap)) {
            return response()->json(['message' => 'No valid backup snapshot found to restore.'], 422);
        }

        DB::transaction(function () use ($company, $snap, $posting) {
            // Soft-delete existing records inside company cleanly before restoring snapshot
            VoucherEntry::where('company_id', $company->id)->update(['is_deleted' => true]);
            VoucherItem::where('company_id', $company->id)->update(['is_deleted' => true]);
            BhavEntry::where('company_id', $company->id)->update(['is_deleted' => true]);
            Note::where('company_id', $company->id)->update(['is_deleted' => true]);
            VoucherBox::where('company_id', $company->id)->update(['is_deleted' => true]);
            BarcodedItemVoucherLink::where('company_id', $company->id)->update(['is_deleted' => true]);
            Voucher::where('company_id', $company->id)->update(['is_deleted' => true]);
            OrderItem::where('company_id', $company->id)->update(['is_deleted' => true]);
            Order::where('company_id', $company->id)->update(['is_deleted' => true]);
            Todo::where('company_id', $company->id)->update(['is_deleted' => true]);
            LedgerPriceList::where('company_id', $company->id)->update(['is_deleted' => true]);
            BarcodedItem::where('company_id', $company->id)->update(['is_deleted' => true]);
            Box::where('company_id', $company->id)->update(['is_deleted' => true]);
            Item::where('company_id', $company->id)->update(['is_deleted' => true]);
            Unit::where('company_id', $company->id)->update(['is_deleted' => true]);
            Ledger::where('company_id', $company->id)->where('is_system', false)->update(['is_deleted' => true]);

            foreach (($snap['configurations'] ?? []) as $cfg) {
                if (! empty($cfg['name'])) {
                    Configuration::updateOrCreate(
                        ['company_id' => $company->id, 'name' => (string) $cfg['name']],
                        ['category' => $cfg['category'] ?? 'Feature', 'value' => (string) ($cfg['value'] ?? '')]
                    );
                }
            }

            foreach (($snap['units'] ?? []) as $u) {
                Unit::create([
                    'company_id' => $company->id,
                    'name' => $u['name'] ?? 'Unit',
                    'short_name' => $u['short_name'] ?? 'u',
                    'unit_precision' => (int) ($u['unit_precision'] ?? 3),
                ]);
            }

            // Restore ledgers (system ledgers matched by name, groups first then child ledgers)
            $ledgerMap = [0 => 0];
            $existingSystem = Ledger::where('company_id', $company->id)->where('is_system', true)->get()->keyBy('name');
            $snapLedgers = collect($snap['ledgers'] ?? [])->sortByDesc(fn ($l) => (bool) ($l['is_group'] ?? false));

            foreach ($snapLedgers as $l) {
                $oldId = (int) ($l['id'] ?? 0);
                $name = (string) ($l['name'] ?? 'Account');
                if (! empty($l['is_system']) && $existingSystem->has($name)) {
                    $sys = $existingSystem->get($name);
                    $sys->update([
                        'opening_balance_currency1' => (float) ($l['opening_balance_currency1'] ?? 0),
                        'opening_balance_currency2' => (float) ($l['opening_balance_currency2'] ?? 0),
                        'opening_balance_currency3' => (float) ($l['opening_balance_currency3'] ?? 0),
                        'is_deleted' => false,
                    ]);
                    $ledgerMap[$oldId] = $sys->id;
                } else {
                    $created = Ledger::create([
                        'company_id' => $company->id,
                        'name' => $name,
                        'under_id' => $ledgerMap[(int) ($l['under_id'] ?? 0)] ?? 0,
                        'is_group' => (bool) ($l['is_group'] ?? false),
                        'is_ledger' => ! (bool) ($l['is_group'] ?? false),
                        'is_system' => false,
                        'locality' => $l['locality'] ?? null,
                        'address' => $l['address'] ?? null,
                        'city' => $l['city'] ?? null,
                        'state' => $l['state'] ?? null,
                        'gstin_no' => $l['gstin_no'] ?? null,
                        'primary_mobile_no' => $l['primary_mobile_no'] ?? null,
                        'credit_period' => $l['credit_period'] ?? null,
                        'credit_limit_level1' => (float) ($l['credit_limit_level1'] ?? 0),
                        'credit_limit_level2' => (float) ($l['credit_limit_level2'] ?? 0),
                        'account_type' => $l['account_type'] ?? '',
                        'opening_balance_currency1' => (float) ($l['opening_balance_currency1'] ?? 0),
                        'opening_balance_currency2' => (float) ($l['opening_balance_currency2'] ?? 0),
                        'opening_balance_currency3' => (float) ($l['opening_balance_currency3'] ?? 0),
                        'current_balance_currency1' => (float) ($l['opening_balance_currency1'] ?? 0),
                        'current_balance_currency2' => (float) ($l['opening_balance_currency2'] ?? 0),
                        'current_balance_currency3' => (float) ($l['opening_balance_currency3'] ?? 0),
                    ]);
                    $ledgerMap[$oldId] = $created->id;
                }
            }

            $itemMap = [0 => 0];
            $snapItems = collect($snap['items'] ?? [])->sortByDesc(fn ($i) => (bool) ($i['is_group'] ?? false));
            foreach ($snapItems as $it) {
                $oldId = (int) ($it['id'] ?? 0);
                $created = Item::create([
                    'company_id' => $company->id,
                    'name' => $it['name'] ?? 'Item',
                    'is_group' => (bool) ($it['is_group'] ?? false),
                    'under_id' => $itemMap[(int) ($it['under_id'] ?? 0)] ?? 0,
                    'price_currency1' => (float) ($it['price_currency1'] ?? 0),
                    'extra_charge_rate1' => (float) ($it['extra_charge_rate1'] ?? 0),
                    'unit_display_name' => $it['unit_display_name'] ?? 'gm',
                    'hsn_sac_code' => $it['hsn_sac_code'] ?? '71131910',
                    'tax_rate' => (float) ($it['tax_rate'] ?? 3.0),
                    'remark' => $it['remark'] ?? null,
                    'gross_opening_stock' => (float) ($it['gross_opening_stock'] ?? 0),
                    'nett_opening_stock' => (float) ($it['nett_opening_stock'] ?? 0),
                    'gross_quantity' => (float) ($it['gross_opening_stock'] ?? 0),
                    'nett_quantity' => (float) ($it['nett_opening_stock'] ?? 0),
                ]);
                $itemMap[$oldId] = $created->id;
            }

            foreach (($snap['price_list'] ?? []) as $p) {
                $lid = $ledgerMap[(int) ($p['ledger_id'] ?? 0)] ?? null;
                $iid = $itemMap[(int) ($p['item_id'] ?? 0)] ?? null;
                if ($lid && $iid) {
                    LedgerPriceList::create([
                        'company_id' => $company->id,
                        'ledger_id' => $lid,
                        'item_id' => $iid,
                        'price_currency1' => (float) ($p['price_currency1'] ?? 0),
                        'extra_charge_rate1' => (float) ($p['extra_charge_rate1'] ?? 0),
                        'unit_display_name' => $p['unit_display_name'] ?? 'gm',
                    ]);
                }
            }

            $boxMap = [];
            foreach (($snap['boxes'] ?? []) as $b) {
                $oldId = (int) ($b['id'] ?? 0);
                $created = Box::create([
                    'company_id' => $company->id,
                    'box_name' => $b['box_name'] ?? 'Box',
                    'gross_wt' => (float) ($b['gross_wt'] ?? 0),
                    'details' => $b['details'] ?? null,
                ]);
                $boxMap[$oldId] = $created->id;
            }

            $barcodeMap = [];
            foreach (($snap['barcoded_items'] ?? []) as $bc) {
                $oldId = (int) ($bc['id'] ?? 0);
                $created = BarcodedItem::create([
                    'company_id' => $company->id,
                    'box_number' => $bc['box_number'] ?? null,
                    'category_name' => $bc['category_name'] ?? null,
                    'product_name' => $bc['product_name'] ?? 'Item',
                    'product_code' => $bc['product_code'] ?? uniqid('BC'),
                    'gross_wt' => (float) ($bc['gross_wt'] ?? 0),
                    'stone_wt' => (float) ($bc['stone_wt'] ?? 0),
                    'net_wt' => (float) ($bc['net_wt'] ?? 0),
                    'purchase_date' => $bc['purchase_date'] ?? now(),
                    'is_sale' => (bool) ($bc['is_sale'] ?? false),
                ]);
                $barcodeMap[$oldId] = $created->id;
            }

            foreach (($snap['orders'] ?? []) as $o) {
                $order = Order::create([
                    'company_id' => $company->id,
                    'order_type' => $o['order_type'] ?? 'order',
                    'order_date' => $o['order_date'] ?? now(),
                    'due_date' => $o['due_date'] ?? null,
                    'party_ledger_id' => $ledgerMap[(int) ($o['party_ledger_id'] ?? 0)] ?? null,
                    'note' => $o['note'] ?? null,
                    'status' => $o['status'] ?? 'Pending',
                ]);
                foreach (($o['items'] ?? []) as $oi) {
                    OrderItem::create([
                        'company_id' => $company->id,
                        'order_id' => $order->id,
                        'item_id' => $itemMap[(int) ($oi['item_id'] ?? 0)] ?? null,
                        'item_name' => $oi['item_name'] ?? 'Item',
                        'quantity' => (float) ($oi['quantity'] ?? 1),
                        'unit_display_name' => $oi['unit_display_name'] ?? 'pcs',
                    ]);
                }
            }

            foreach (($snap['todos'] ?? []) as $t) {
                Todo::create([
                    'company_id' => $company->id,
                    'ledger_id' => $ledgerMap[(int) ($t['ledger_id'] ?? 0)] ?? null,
                    'todo_date' => $t['todo_date'] ?? now(),
                    'details' => $t['details'] ?? '',
                    'is_completed' => (bool) ($t['is_completed'] ?? false),
                ]);
            }

            foreach (($snap['vouchers'] ?? []) as $v) {
                $partyId = $ledgerMap[(int) ($v['party_ledger_id'] ?? 0)] ?? null;
                if (! $partyId) {
                    continue;
                }
                $vItems = [];
                foreach (($v['items'] ?? []) as $vi) {
                    $vItems[] = [
                        'item_id' => $itemMap[(int) ($vi['item_id'] ?? 0)] ?? null,
                        'item_name' => $vi['item_name'] ?? 'Item',
                        'quantity' => abs((float) ($vi['quantity'] ?? 0)),
                        'less_quantity' => abs((float) ($vi['less_quantity'] ?? 0)),
                        'rate1' => (float) ($vi['rate1'] ?? 0),
                        'extra_charge_rate1' => (float) ($vi['extra_charge_rate1'] ?? 0),
                        'total1' => abs((float) ($vi['total1'] ?? 0)),
                        'unit_display_name' => $vi['unit_display_name'] ?? 'gm',
                        'tax_rate' => (float) ($vi['tax_rate'] ?? 0),
                    ];
                }
                $vBoxes = [];
                foreach (($v['boxes'] ?? []) as $vb) {
                    $mappedBox = $boxMap[(int) ($vb['box_id'] ?? 0)] ?? null;
                    if ($mappedBox) {
                        $vBoxes[] = $mappedBox;
                    }
                }
                $savedV = $posting->saveVoucher($company, [
                    'type' => $v['type'] ?? 'Sales',
                    'voucher_number' => $v['voucher_number'] ?? null,
                    'voucher_date' => $v['voucher_date'] ?? now(),
                    'party_ledger_id' => $partyId,
                    'voucher_ledger_id' => $ledgerMap[(int) ($v['voucher_ledger_id'] ?? 0)] ?? null,
                    'amount_currency1' => abs((float) ($v['amount_currency1'] ?? 0)),
                    'narration' => $v['narration'] ?? null,
                    'items' => $vItems,
                    'box_ids' => $vBoxes,
                    'note' => ! empty($v['notes'][0]['content']) ? $v['notes'][0]['content'] : null,
                    'bhav' => ! empty($v['bhav_entries'][0]) ? $v['bhav_entries'][0] : null,
                ]);
                if (! empty($v['is_freeze'])) {
                    $savedV->update(['is_freeze' => true, 'freeze_date' => $v['freeze_date'] ?? now(), 'freeze_in' => $v['freeze_in'] ?? 'Restored']);
                }
            }

            $posting->recalculateCompanyBalances($company);
            $posting->recalculateCompanyStock($company);
        });

        $this->createSnapshot($company, $request->user()->id, $drive);

        return response()->json($this->buildSnapshotArray($company, true));
    }

    public function listBackups(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $backups = CompanyBackup::where('company_id', $company->id)
            ->select(['id', 'company_id', 'storage_type', 'drive_file_id', 'drive_web_view_link', 'size_bytes', 'created_at'])
            ->orderByDesc('id')
            ->limit(20)
            ->get();

        return response()->json(['backups' => $backups]);
    }

    public function latestBackup(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $latest = CompanyBackup::where('company_id', $company->id)->orderByDesc('id')->first();
        if (! $latest) {
            return response()->json(['snapshot' => $this->buildSnapshotArray($company, true)]);
        }

        return response()->json([
            'backup_id' => $latest->id,
            'created_at' => $latest->created_at,
            'snapshot' => json_decode($latest->snapshot_json, true),
        ]);
    }

    public function createSnapshot(Company $company, ?int $userId, GoogleDriveStorageService $drive): array
    {
        $snapshot = $this->buildSnapshotArray($company, true);
        $json = json_encode($snapshot);
        $folder = "company_{$company->id}_".preg_replace('/[^A-Za-z0-9_-]+/', '_', $company->name);
        $fileName = sprintf('company_%d_backup_%s.json', $company->id, now()->format('Ymd_His'));

        $driveRes = [
            'storage' => 'database',
            'drive_file_id' => null,
            'web_view_link' => null,
        ];
        try {
            $driveRes = $drive->uploadContent($fileName, $json, 'application/json', "{$folder}/backups");
        } catch (\Throwable) {
            // Keep sync non-blocking if Drive quota/token fails
        }

        $backup = CompanyBackup::create([
            'company_id' => $company->id,
            'user_id' => $userId,
            'storage_type' => $driveRes['storage'],
            'drive_file_id' => $driveRes['drive_file_id'],
            'drive_web_view_link' => $driveRes['web_view_link'],
            'snapshot_json' => $json,
            'size_bytes' => strlen($json),
        ]);

        // Also mirror readable CSV & latest JSON directly into company folder on Google Drive
        if ($drive->isConfigured()) {
            try {
                $drive->upsertContent('latest_full_backup.json', $json, 'application/json', $folder);
                $drive->upsertContent('company_info.json', json_encode($snapshot['company'], JSON_PRETTY_PRINT), 'application/json', $folder);
                $drive->upsertContent('ledgers.csv', $this->toCsv(
                    ['ID', 'Name', 'IsGroup', 'AccountType', 'OpeningBalance', 'CurrentBalance', 'City', 'Mobile', 'GSTIN'],
                    collect($snapshot['ledgers'])->map(fn ($l) => [
                        $l['id'] ?? '', $l['name'] ?? '', ! empty($l['is_group']) ? 'Yes' : 'No',
                        $l['account_type'] ?? '', $l['opening_balance_currency1'] ?? 0, $l['current_balance_currency1'] ?? 0,
                        $l['city'] ?? '', $l['primary_mobile_no'] ?? '', $l['gstin_no'] ?? '',
                    ])->all()
                ), 'text/csv', $folder);
                $drive->upsertContent('stock_items.csv', $this->toCsv(
                    ['ID', 'Name', 'IsGroup', 'Rate', 'Unit', 'HSN', 'Tax%', 'GrossQty', 'NettQty'],
                    collect($snapshot['items'])->map(fn ($i) => [
                        $i['id'] ?? '', $i['name'] ?? '', ! empty($i['is_group']) ? 'Yes' : 'No',
                        $i['price_currency1'] ?? 0, $i['unit_display_name'] ?? '', $i['hsn_sac_code'] ?? '',
                        $i['tax_rate'] ?? 0, $i['gross_quantity'] ?? 0, $i['nett_quantity'] ?? 0,
                    ])->all()
                ), 'text/csv', $folder);
                $drive->upsertContent('vouchers.csv', $this->toCsv(
                    ['ID', 'Date', 'Type', 'VoucherNo', 'PartyLedgerID', 'Amount', 'Narration', 'Frozen'],
                    collect($snapshot['vouchers'])->map(fn ($v) => [
                        $v['id'] ?? '', $v['voucher_date'] ?? '', $v['type'] ?? '',
                        $v['voucher_number'] ?? '', $v['party_ledger_id'] ?? '', $v['amount_currency1'] ?? 0,
                        $v['narration'] ?? '', ! empty($v['is_freeze']) ? 'Yes' : 'No',
                    ])->all()
                ), 'text/csv', $folder);
            } catch (\Throwable) {
                // Keep sync resilient even if Drive mirror fails temporarily
            }
        }

        // Keep last 15 snapshots per company so Neon free DB storage stays lean
        $oldRows = CompanyBackup::where('company_id', $company->id)->orderByDesc('id')->skip(15)->take(50)->get();
        if ($oldRows->isNotEmpty()) {
            foreach ($oldRows as $old) {
                $drive->deleteFile($old->drive_file_id, null);
            }
            CompanyBackup::whereIn('id', $oldRows->pluck('id'))->delete();
        }

        return [
            'backup_id' => $backup->id,
            'storage' => $driveRes['storage'],
            'drive_file_id' => $driveRes['drive_file_id'],
            'size_bytes' => strlen($json),
            'created_at' => $backup->created_at,
        ];
    }

    private function toCsv(array $headers, array $rows): string
    {
        $fp = fopen('php://temp', 'r+');
        fputcsv($fp, $headers);
        foreach ($rows as $row) {
            fputcsv($fp, $row);
        }
        rewind($fp);
        $csv = stream_get_contents($fp) ?: '';
        fclose($fp);

        return $csv;
    }

    private function buildSnapshotArray(Company $company, bool $includeBhav = false): array
    {
        $arr = [
            'exported_at' => now()->toIso8601String(),
            'server_time' => now()->toIso8601String(),
            'company' => $company->fresh()->toArray(),
            'configurations' => $company->configurations()->get()->toArray(),
            'ledgers' => $company->ledgers()->where('is_deleted', false)->orderByDesc('is_system')->orderBy('name')->get()->toArray(),
            'units' => Unit::where('company_id', $company->id)->where('is_deleted', false)->orderBy('name')->get()->toArray(),
            'items' => $company->items()->where('is_deleted', false)->orderBy('name')->get()->toArray(),
            'price_list' => LedgerPriceList::where('company_id', $company->id)->where('is_deleted', false)->get()->toArray(),
            'boxes' => Box::where('company_id', $company->id)->where('is_deleted', false)->orderBy('box_name')->get()->toArray(),
            'barcoded_items' => BarcodedItem::where('company_id', $company->id)->where('is_deleted', false)->orderByDesc('id')->get()->toArray(),
            'orders' => Order::with(['party', 'items'])->where('company_id', $company->id)->where('is_deleted', false)->orderByDesc('order_date')->get()->toArray(),
            'todos' => Todo::with('ledger')->where('company_id', $company->id)->where('is_deleted', false)->orderBy('todo_date')->get()->toArray(),
            'vouchers' => $company->vouchers()->with(['partyLedger', 'voucherLedger', 'items', 'entries', 'bhavEntries', 'notes', 'attachments', 'boxes.box'])
                ->where('is_deleted', false)
                ->orderByDesc('voucher_date')
                ->orderByDesc('id')
                ->get()
                ->toArray(),
        ];
        if ($includeBhav) {
            $arr['bhav_entries'] = BhavEntry::with('party')->where('company_id', $company->id)->where('is_deleted', false)->orderByDesc('bhav_date')->get()->toArray();
        }

        return $arr;
    }
}
