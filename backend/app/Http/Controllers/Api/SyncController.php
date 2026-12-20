<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\BarcodedItem;
use App\Models\BhavEntry;
use App\Models\Box;
use App\Models\Company;
use App\Models\CompanyBackup;
use App\Models\Configuration;
use App\Models\Item;
use App\Models\Ledger;
use App\Models\LedgerPriceList;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Todo;
use App\Models\Unit;
use App\Models\Voucher;
use App\Services\GoogleDriveStorageService;
use App\Services\VoucherPostingService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class SyncController extends Controller
{
    public function bootstrap(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');

        $payload = [
            'server_time' => now()->toIso8601String(),
            'company' => $company,
            'configurations' => Configuration::where('company_id', $company->id)->get(),
            'ledgers' => Ledger::where('company_id', $company->id)->where('is_deleted', false)->orderBy('is_system', 'desc')->orderBy('name')->get(),
            'units' => Unit::where('company_id', $company->id)->where('is_deleted', false)->orderBy('name')->get(),
            'items' => Item::where('company_id', $company->id)->where('is_deleted', false)->orderBy('name')->get(),
            'price_list' => LedgerPriceList::where('company_id', $company->id)->where('is_deleted', false)->get(),
            'boxes' => Box::where('company_id', $company->id)->where('is_deleted', false)->orderBy('box_name')->get(),
            'barcoded_items' => BarcodedItem::where('company_id', $company->id)->where('is_deleted', false)->orderByDesc('id')->get(),
            'orders' => Order::with(['party', 'items'])->where('company_id', $company->id)->where('is_deleted', false)->orderByDesc('order_date')->get(),
            'todos' => Todo::with('ledger')->where('company_id', $company->id)->where('is_deleted', false)->orderBy('todo_date')->get(),
            'vouchers' => Voucher::with(['partyLedger', 'voucherLedger', 'items', 'bhavEntries', 'notes', 'attachments', 'boxes.box'])
                ->where('company_id', $company->id)
                ->where('is_deleted', false)
                ->orderByDesc('voucher_date')
                ->orderByDesc('id')
                ->get(),
            'bhav_entries' => BhavEntry::with('party')->where('company_id', $company->id)->where('is_deleted', false)->orderByDesc('bhav_date')->get(),
        ];

        return response()->json($payload);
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
            'box' => [],
            'barcoded_item' => [],
            'order' => [],
            'todo' => [],
            'voucher' => [],
        ];

        $resolveId = function (string $entity, $rawId) use (&$idMap) {
            if ($rawId === null) {
                return null;
            }
            $key = (string) $rawId;

            return $idMap[$entity][$key] ?? (int) $rawId;
        };

        $applied = 0;

        DB::transaction(function () use ($company, $ops, &$idMap, $resolveId, $posting, &$applied) {
            foreach ($ops as $op) {
                $entity = (string) ($op['entity'] ?? '');
                $action = (string) ($op['action'] ?? '');
                $localId = $op['local_id'] ?? null;
                $data = (array) ($op['payload'] ?? []);

                if ($entity === 'ledger') {
                    if ($action === 'upsert') {
                        $remoteId = $resolveId('ledger', $op['remote_id'] ?? null);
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
                        ];
                        if ($remoteId && $remoteId > 0) {
                            Ledger::where('company_id', $company->id)->where('id', $remoteId)->update($attrs);
                            if ($localId !== null) {
                                $idMap['ledger'][(string) $localId] = $remoteId;
                            }
                        } else {
                            $attrs['current_balance_currency1'] = $open1;
                            $created = Ledger::create($attrs);
                            if ($localId !== null) {
                                $idMap['ledger'][(string) $localId] = $created->id;
                            }
                        }
                    } elseif ($action === 'delete') {
                        $remoteId = $resolveId('ledger', $op['remote_id'] ?? $localId);
                        if ($remoteId && $remoteId > 0) {
                            Ledger::where('company_id', $company->id)->where('id', $remoteId)->where('is_system', false)->update(['is_deleted' => true]);
                        }
                    }
                    $applied++;
                } elseif ($entity === 'item') {
                    if ($action === 'upsert') {
                        $remoteId = $resolveId('item', $op['remote_id'] ?? null);
                        $grossOpen = (float) ($data['gross_opening_stock'] ?? 0);
                        $nettOpen = (float) ($data['nett_opening_stock'] ?? $grossOpen);
                        $attrs = [
                            'company_id' => $company->id,
                            'name' => $data['name'] ?? 'Item',
                            'is_group' => (bool) ($data['is_group'] ?? false),
                            'under_id' => $resolveId('item', $data['under_id'] ?? 0) ?? 0,
                            'price_currency1' => (float) ($data['price_currency1'] ?? 0),
                            'extra_charge_rate1' => (float) ($data['extra_charge_rate1'] ?? 0),
                            'unit_display_name' => $data['unit_display_name'] ?? 'gm',
                            'hsn_sac_code' => $data['hsn_sac_code'] ?? '71131910',
                            'tax_rate' => (float) ($data['tax_rate'] ?? 3.0),
                            'remark' => $data['remark'] ?? null,
                            'gross_opening_stock' => $grossOpen,
                            'nett_opening_stock' => $nettOpen,
                        ];
                        if ($remoteId && $remoteId > 0) {
                            Item::where('company_id', $company->id)->where('id', $remoteId)->update($attrs);
                            if ($localId !== null) {
                                $idMap['item'][(string) $localId] = $remoteId;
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
                        $remoteId = $resolveId('item', $op['remote_id'] ?? $localId);
                        if ($remoteId && $remoteId > 0) {
                            Item::where('company_id', $company->id)->where('id', $remoteId)->update(['is_deleted' => true]);
                        }
                    }
                    $applied++;
                } elseif ($entity === 'unit') {
                    if ($action === 'upsert') {
                        $remoteId = $resolveId('unit', $op['remote_id'] ?? null);
                        $attrs = [
                            'company_id' => $company->id,
                            'name' => $data['name'] ?? 'Unit',
                            'short_name' => $data['short_name'] ?? 'u',
                            'unit_precision' => (int) ($data['unit_precision'] ?? 3),
                        ];
                        if ($remoteId && $remoteId > 0) {
                            Unit::where('company_id', $company->id)->where('id', $remoteId)->update($attrs);
                        } else {
                            $created = Unit::create($attrs);
                            if ($localId !== null) {
                                $idMap['unit'][(string) $localId] = $created->id;
                            }
                        }
                    } elseif ($action === 'delete') {
                        $remoteId = $resolveId('unit', $op['remote_id'] ?? $localId);
                        if ($remoteId && $remoteId > 0) {
                            Unit::where('company_id', $company->id)->where('id', $remoteId)->update(['is_deleted' => true]);
                        }
                    }
                    $applied++;
                } elseif ($entity === 'box') {
                    if ($action === 'upsert') {
                        $remoteId = $resolveId('box', $op['remote_id'] ?? null);
                        $attrs = [
                            'company_id' => $company->id,
                            'box_name' => $data['box_name'] ?? 'Box',
                            'gross_wt' => (float) ($data['gross_wt'] ?? 0),
                            'details' => $data['details'] ?? null,
                        ];
                        if ($remoteId && $remoteId > 0) {
                            Box::where('company_id', $company->id)->where('id', $remoteId)->update($attrs);
                        } else {
                            $created = Box::create($attrs);
                            if ($localId !== null) {
                                $idMap['box'][(string) $localId] = $created->id;
                            }
                        }
                    } elseif ($action === 'delete') {
                        $remoteId = $resolveId('box', $op['remote_id'] ?? $localId);
                        if ($remoteId && $remoteId > 0) {
                            Box::where('company_id', $company->id)->where('id', $remoteId)->update(['is_deleted' => true]);
                        }
                    }
                    $applied++;
                } elseif ($entity === 'barcoded_item') {
                    if ($action === 'upsert') {
                        $gross = (float) ($data['gross_wt'] ?? 0);
                        $stone = (float) ($data['stone_wt'] ?? 0);
                        $created = BarcodedItem::create([
                            'company_id' => $company->id,
                            'box_number' => $data['box_number'] ?? null,
                            'category_name' => $data['category_name'] ?? null,
                            'product_name' => $data['product_name'] ?? 'Item',
                            'product_code' => $data['product_code'] ?? uniqid('BC'),
                            'gross_wt' => $gross,
                            'stone_wt' => $stone,
                            'net_wt' => isset($data['net_wt']) ? (float) $data['net_wt'] : max(0, $gross - $stone),
                            'purchase_date' => now(),
                            'is_sale' => false,
                        ]);
                        if ($localId !== null) {
                            $idMap['barcoded_item'][(string) $localId] = $created->id;
                        }
                    }
                    $applied++;
                } elseif ($entity === 'order') {
                    if ($action === 'upsert') {
                        $remoteId = $resolveId('order', $op['remote_id'] ?? null);
                        if ($remoteId && $remoteId > 0) {
                            Order::where('company_id', $company->id)->where('id', $remoteId)->update([
                                'status' => $data['status'] ?? 'Pending',
                                'note' => $data['note'] ?? null,
                            ]);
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
                    }
                    $applied++;
                } elseif ($entity === 'todo') {
                    if ($action === 'upsert') {
                        $remoteId = $resolveId('todo', $op['remote_id'] ?? null);
                        if ($remoteId && $remoteId > 0) {
                            Todo::where('company_id', $company->id)->where('id', $remoteId)->update([
                                'is_completed' => (bool) ($data['is_completed'] ?? false),
                                'details' => $data['details'] ?? '',
                            ]);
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
                        $remoteId = $resolveId('voucher', $op['remote_id'] ?? null);
                        $existing = ($remoteId && $remoteId > 0)
                            ? Voucher::where('company_id', $company->id)->where('id', $remoteId)->where('is_deleted', false)->first()
                            : null;
                        $saved = $posting->saveVoucher($company, $data, $existing);
                        if ($localId !== null) {
                            $idMap['voucher'][(string) $localId] = $saved->id;
                        }
                    } elseif ($action === 'delete') {
                        $remoteId = $resolveId('voucher', $op['remote_id'] ?? $localId);
                        if ($remoteId && $remoteId > 0) {
                            $v = Voucher::where('company_id', $company->id)->where('id', $remoteId)->where('is_deleted', false)->first();
                            if ($v && ! $v->is_freeze) {
                                $posting->deleteVoucher($company, $v);
                            }
                        }
                    } elseif ($action === 'freeze') {
                        $remoteId = $resolveId('voucher', $op['remote_id'] ?? $localId);
                        if ($remoteId && $remoteId > 0) {
                            $v = Voucher::where('company_id', $company->id)->where('id', $remoteId)->first();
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
            return response()->json(['snapshot' => $this->buildSnapshotArray($company)]);
        }

        return response()->json([
            'backup_id' => $latest->id,
            'created_at' => $latest->created_at,
            'snapshot' => json_decode($latest->snapshot_json, true),
        ]);
    }

    public function createSnapshot(Company $company, ?int $userId, GoogleDriveStorageService $drive): array
    {
        $snapshot = $this->buildSnapshotArray($company);
        $json = json_encode($snapshot);
        $fileName = sprintf('company_%d_backup_%s.json', $company->id, now()->format('Ymd_His'));
        $driveRes = $drive->uploadContent($fileName, $json, 'application/json', "company_{$company->id}/backups");

        $backup = CompanyBackup::create([
            'company_id' => $company->id,
            'user_id' => $userId,
            'storage_type' => $driveRes['storage'],
            'drive_file_id' => $driveRes['drive_file_id'],
            'drive_web_view_link' => $driveRes['web_view_link'],
            'snapshot_json' => $json,
            'size_bytes' => strlen($json),
        ]);

        // Keep last 15 snapshots per company so Neon free DB storage stays lean
        $oldIds = CompanyBackup::where('company_id', $company->id)->orderByDesc('id')->skip(15)->take(50)->pluck('id');
        if ($oldIds->isNotEmpty()) {
            CompanyBackup::whereIn('id', $oldIds)->delete();
        }

        return [
            'backup_id' => $backup->id,
            'storage' => $driveRes['storage'],
            'drive_file_id' => $driveRes['drive_file_id'],
            'size_bytes' => strlen($json),
            'created_at' => $backup->created_at,
        ];
    }

    private function buildSnapshotArray(Company $company): array
    {
        return [
            'exported_at' => now()->toIso8601String(),
            'company' => $company->toArray(),
            'configurations' => $company->configurations()->get()->toArray(),
            'ledgers' => $company->ledgers()->where('is_deleted', false)->get()->toArray(),
            'units' => Unit::where('company_id', $company->id)->where('is_deleted', false)->get()->toArray(),
            'items' => $company->items()->where('is_deleted', false)->get()->toArray(),
            'price_list' => LedgerPriceList::where('company_id', $company->id)->where('is_deleted', false)->get()->toArray(),
            'boxes' => Box::where('company_id', $company->id)->where('is_deleted', false)->get()->toArray(),
            'barcoded_items' => BarcodedItem::where('company_id', $company->id)->where('is_deleted', false)->get()->toArray(),
            'orders' => Order::with('items')->where('company_id', $company->id)->where('is_deleted', false)->get()->toArray(),
            'todos' => Todo::where('company_id', $company->id)->where('is_deleted', false)->get()->toArray(),
            'vouchers' => $company->vouchers()->with(['items', 'entries', 'bhavEntries', 'notes', 'attachments', 'boxes'])->where('is_deleted', false)->get()->toArray(),
        ];
    }
}
