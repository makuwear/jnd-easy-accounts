<?php

namespace App\Services;

use App\Models\BarcodedItem;
use App\Models\BarcodedItemVoucherLink;
use App\Models\BhavEntry;
use App\Models\Company;
use App\Models\Item;
use App\Models\Ledger;
use App\Models\Note;
use App\Models\Voucher;
use App\Models\VoucherBox;
use App\Models\VoucherEntry;
use App\Models\VoucherItem;
use Illuminate\Support\Facades\DB;

class VoucherPostingService
{
    public function saveVoucher(Company $company, array $data, ?Voucher $existing = null): Voucher
    {
        return DB::transaction(function () use ($company, $data, $existing) {
            $type = $data['type'];
            $partyLedgerId = (int) $data['party_ledger_id'];
            $voucherLedgerId = $this->resolveVoucherLedgerId($company, $type, $data['voucher_ledger_id'] ?? null);

            $amt1 = (float) ($data['amount_currency1'] ?? 0);
            $amt2 = (float) ($data['amount_currency2'] ?? 0);
            $amt3 = (float) ($data['amount_currency3'] ?? 0);
            $itemsInput = $data['items'] ?? [];

            $itemsTotal1 = 0.0;
            $itemsTotal2 = 0.0;
            $itemsTotal3 = 0.0;
            $taxableTotal = 0.0;
            $taxTotal = 0.0;

            foreach ($itemsInput as $itemRow) {
                $qty = (float) ($itemRow['quantity'] ?? 0);
                $lessQty = (float) ($itemRow['less_quantity'] ?? 0);
                $rate1 = (float) ($itemRow['rate1'] ?? 0);
                $rate2 = (float) ($itemRow['rate2'] ?? 0);
                $rate3 = (float) ($itemRow['rate3'] ?? 0);
                $extraQty = (float) ($itemRow['extra_charge_quantity'] ?? $qty);
                $extraRate1 = (float) ($itemRow['extra_charge_rate1'] ?? 0);
                $extraRate2 = (float) ($itemRow['extra_charge_rate2'] ?? 0);
                $extraRate3 = (float) ($itemRow['extra_charge_rate3'] ?? 0);

                $line1 = isset($itemRow['total1']) ? (float) $itemRow['total1'] : ($qty * $rate1 + $extraQty * $extraRate1);
                $line2 = isset($itemRow['total2']) ? (float) $itemRow['total2'] : ($qty * $rate2 + $extraQty * $extraRate2);
                $line3 = isset($itemRow['total3']) ? (float) $itemRow['total3'] : ($qty * $rate3 + $extraQty * $extraRate3);
                $taxRate = (float) ($itemRow['tax_rate'] ?? 0);
                $taxable = (float) ($itemRow['taxable_amount'] ?? $line1);

                $itemsTotal1 += $line1;
                $itemsTotal2 += $line2;
                $itemsTotal3 += $line3;
                $taxableTotal += $taxable;
                $taxTotal += ($taxable * $taxRate / 100.0);
            }

            if ($amt1 == 0.0 && $itemsTotal1 > 0.0) {
                $amt1 = $itemsTotal1;
            }
            if ($amt2 == 0.0 && $itemsTotal2 > 0.0) {
                $amt2 = $itemsTotal2;
            }
            if ($amt3 == 0.0 && $itemsTotal3 > 0.0) {
                $amt3 = $itemsTotal3;
            }

            $cgst = (float) ($data['cgst_amount'] ?? ($taxTotal / 2));
            $sgst = (float) ($data['sgst_amount'] ?? ($taxTotal / 2));
            $igst = (float) ($data['igst_amount'] ?? 0);
            $discPct = (float) ($data['discount_percent'] ?? 0);
            $discAmt = (float) ($data['discount_amount'] ?? 0);

            if ($existing) {
                $this->clearVoucherChildren($company, $existing);
                $existing->update([
                    'type' => $type,
                    'voucher_number' => $data['voucher_number'] ?? $existing->voucher_number,
                    'voucher_date' => $data['voucher_date'],
                    'amount_currency1' => $amt1,
                    'amount_currency2' => $amt2,
                    'amount_currency3' => $amt3,
                    'taxable_amount' => $taxableTotal,
                    'cgst_amount' => $cgst,
                    'sgst_amount' => $sgst,
                    'igst_amount' => $igst,
                    'tax_mode' => $data['tax_mode'] ?? 'On Approval',
                    'tax_type' => $data['tax_type'] ?? null,
                    'discount_percent' => $discPct,
                    'discount_amount' => $discAmt,
                    'receipt_payment_type' => $data['receipt_payment_type'] ?? null,
                    'receipt_payment_amount' => (float) ($data['receipt_payment_amount'] ?? 0),
                    'narration' => $data['narration'] ?? null,
                    'party_ledger_id' => $partyLedgerId,
                    'voucher_ledger_id' => $voucherLedgerId,
                ]);
                $voucher = $existing->fresh();
            } else {
                $count = Voucher::where('company_id', $company->id)->where('type', $type)->count() + 1;
                $prefix = strtoupper(substr(preg_replace('/\s+/', '', $type), 0, 3));
                $voucher = Voucher::create([
                    'company_id' => $company->id,
                    'type' => $type,
                    'voucher_number' => $data['voucher_number'] ?? sprintf('%s-%04d', $prefix, $count),
                    'voucher_date' => $data['voucher_date'],
                    'amount_currency1' => $amt1,
                    'amount_currency2' => $amt2,
                    'amount_currency3' => $amt3,
                    'taxable_amount' => $taxableTotal,
                    'cgst_amount' => $cgst,
                    'sgst_amount' => $sgst,
                    'igst_amount' => $igst,
                    'tax_mode' => $data['tax_mode'] ?? 'On Approval',
                    'tax_type' => $data['tax_type'] ?? null,
                    'discount_percent' => $discPct,
                    'discount_amount' => $discAmt,
                    'receipt_payment_type' => $data['receipt_payment_type'] ?? null,
                    'receipt_payment_amount' => (float) ($data['receipt_payment_amount'] ?? 0),
                    'narration' => $data['narration'] ?? null,
                    'party_ledger_id' => $partyLedgerId,
                    'voucher_ledger_id' => $voucherLedgerId,
                ]);
            }

            // Double-entry sign convention matching legacy EasyAccount DB (Short_Debit='+', Short_Credit='-'):
            // Sales / Payment / Purchase Return => party is debited (+), counter ledger is credited (-)
            // Purchase / Receipt / Sale Return => party is credited (-), counter ledger is debited (+)
            // Transfer / Bhav => direct bhav amounts on party without counter reversal
            $isTransfer = in_array($type, ['Transfer', 'Bhav'], true);
            $isDebitParty = in_array($type, ['Sales', 'Payment', 'Purchase Return'], true);
            $partySign = $isTransfer ? 1 : ($isDebitParty ? 1 : -1);
            $counterSign = -$partySign;

            VoucherEntry::create([
                'company_id' => $company->id,
                'voucher_id' => $voucher->id,
                'ledger_id' => $partyLedgerId,
                'amount_currency1' => $partySign * $amt1,
                'amount_currency2' => $partySign * $amt2,
                'amount_currency3' => $partySign * $amt3,
                'entry_type' => $isTransfer ? 'Transfer' : 'Amount',
            ]);

            if (! $isTransfer && $voucherLedgerId) {
                VoucherEntry::create([
                    'company_id' => $company->id,
                    'voucher_id' => $voucher->id,
                    'ledger_id' => $voucherLedgerId,
                    'amount_currency1' => $counterSign * $amt1,
                    'amount_currency2' => $counterSign * $amt2,
                    'amount_currency3' => $counterSign * $amt3,
                    'entry_type' => $type.' Counter',
                ]);
            }

            // Stock sign: Sales / Payment / Purchase Return reduce stock (-), Purchase / Receipt / Sale Return add stock (+)
            $stockSign = $isDebitParty ? -1 : 1;
            foreach ($itemsInput as $itemRow) {
                $qty = (float) ($itemRow['quantity'] ?? 0);
                $lessQty = (float) ($itemRow['less_quantity'] ?? 0);
                $rate1 = (float) ($itemRow['rate1'] ?? 0);
                $rate2 = (float) ($itemRow['rate2'] ?? 0);
                $rate3 = (float) ($itemRow['rate3'] ?? 0);
                $extraQty = (float) ($itemRow['extra_charge_quantity'] ?? $qty);
                $extraRate1 = (float) ($itemRow['extra_charge_rate1'] ?? 0);
                $extraRate2 = (float) ($itemRow['extra_charge_rate2'] ?? 0);
                $extraRate3 = (float) ($itemRow['extra_charge_rate3'] ?? 0);

                $line1 = isset($itemRow['total1']) ? (float) $itemRow['total1'] : ($qty * $rate1 + $extraQty * $extraRate1);
                $line2 = isset($itemRow['total2']) ? (float) $itemRow['total2'] : ($qty * $rate2 + $extraQty * $extraRate2);
                $line3 = isset($itemRow['total3']) ? (float) $itemRow['total3'] : ($qty * $rate3 + $extraQty * $extraRate3);

                $isReturn = (bool) ($itemRow['is_return'] ?? false);
                $lineStockSign = $isReturn ? -$stockSign : $stockSign;

                VoucherItem::create([
                    'company_id' => $company->id,
                    'voucher_id' => $voucher->id,
                    'item_id' => $itemRow['item_id'] ?? null,
                    'item_name' => $itemRow['item_name'] ?? 'Item',
                    'quantity' => $lineStockSign * abs($qty),
                    'less_quantity' => $lineStockSign * abs($lessQty),
                    'rate1' => $rate1,
                    'rate2' => $rate2,
                    'rate3' => $rate3,
                    'extra_charge_quantity' => $lineStockSign * abs($extraQty),
                    'extra_charge_rate1' => $extraRate1,
                    'extra_charge_rate2' => $extraRate2,
                    'extra_charge_rate3' => $extraRate3,
                    'total1' => $lineStockSign * abs($line1),
                    'total2' => $lineStockSign * abs($line2),
                    'total3' => $lineStockSign * abs($line3),
                    'unit_display_name' => $itemRow['unit_display_name'] ?? null,
                    'taxable_amount' => (float) ($itemRow['taxable_amount'] ?? abs($line1)),
                    'tax_rate' => (float) ($itemRow['tax_rate'] ?? 0),
                    'is_return' => $isReturn,
                ]);
            }

            if (! empty($data['bhav'])) {
                $b = $data['bhav'];
                BhavEntry::create([
                    'company_id' => $company->id,
                    'voucher_id' => $voucher->id,
                    'party_account_id' => $partyLedgerId,
                    'debit_amount1' => (float) ($b['debit_amount1'] ?? 0),
                    'debit_amount2' => (float) ($b['debit_amount2'] ?? 0),
                    'debit_amount3' => (float) ($b['debit_amount3'] ?? 0),
                    'credit_amount1' => (float) ($b['credit_amount1'] ?? 0),
                    'credit_amount2' => (float) ($b['credit_amount2'] ?? 0),
                    'credit_amount3' => (float) ($b['credit_amount3'] ?? 0),
                    'bhav_type' => $b['bhav_type'] ?? $type,
                    'bhav_date' => $b['bhav_date'] ?? $data['voucher_date'],
                    'narration' => $b['narration'] ?? null,
                ]);
            }

            if (! empty($data['note'])) {
                Note::create([
                    'company_id' => $company->id,
                    'voucher_id' => $voucher->id,
                    'note_type' => 'Voucher',
                    'content' => $data['note'],
                ]);
            }

            if (! empty($data['box_ids']) && is_array($data['box_ids'])) {
                foreach ($data['box_ids'] as $boxRow) {
                    $boxId = is_array($boxRow) ? $boxRow['box_id'] : $boxRow;
                    $grossWt = is_array($boxRow) ? (float) ($boxRow['gross_wt'] ?? 0) : 0;
                    VoucherBox::create([
                        'company_id' => $company->id,
                        'voucher_id' => $voucher->id,
                        'box_id' => $boxId,
                        'gross_wt' => $grossWt,
                    ]);
                }
            }

            if (! empty($data['barcoded_item_ids']) && is_array($data['barcoded_item_ids'])) {
                foreach ($data['barcoded_item_ids'] as $barcodeId) {
                    BarcodedItemVoucherLink::create([
                        'company_id' => $company->id,
                        'voucher_id' => $voucher->id,
                        'barcoded_item_id' => $barcodeId,
                    ]);
                    if ($type === 'Sales') {
                        BarcodedItem::where('company_id', $company->id)
                            ->where('id', $barcodeId)
                            ->update([
                                'is_sale' => true,
                                'sale_date' => $data['voucher_date'],
                                'sale_voucher_id' => $voucher->id,
                            ]);
                    } elseif ($type === 'Sale Return') {
                        BarcodedItem::where('company_id', $company->id)
                            ->where('id', $barcodeId)
                            ->update([
                                'is_sale' => false,
                                'sale_date' => null,
                                'sale_voucher_id' => null,
                            ]);
                    }
                }
            }

            $this->recalculateCompanyBalances($company);
            $this->recalculateCompanyStock($company);

            return $voucher->load(['partyLedger', 'voucherLedger', 'items', 'entries', 'bhavEntries', 'notes', 'attachments', 'boxes.box']);
        });
    }

    public function deleteVoucher(Company $company, Voucher $voucher): void
    {
        DB::transaction(function () use ($company, $voucher) {
            $this->clearVoucherChildren($company, $voucher);
            $voucher->update(['is_deleted' => true]);
            $this->recalculateCompanyBalances($company);
            $this->recalculateCompanyStock($company);
        });
    }

    private function clearVoucherChildren(Company $company, Voucher $voucher): void
    {
        VoucherEntry::where('company_id', $company->id)->where('voucher_id', $voucher->id)->update(['is_deleted' => true]);
        VoucherItem::where('company_id', $company->id)->where('voucher_id', $voucher->id)->update(['is_deleted' => true]);
        BhavEntry::where('company_id', $company->id)->where('voucher_id', $voucher->id)->update(['is_deleted' => true]);
        Note::where('company_id', $company->id)->where('voucher_id', $voucher->id)->update(['is_deleted' => true]);
        VoucherBox::where('company_id', $company->id)->where('voucher_id', $voucher->id)->update(['is_deleted' => true]);

        $linkedIds = BarcodedItemVoucherLink::where('company_id', $company->id)
            ->where('voucher_id', $voucher->id)
            ->where('is_deleted', false)
            ->pluck('barcoded_item_id');

        if ($voucher->type === 'Sales' && $linkedIds->isNotEmpty()) {
            BarcodedItem::where('company_id', $company->id)
                ->whereIn('id', $linkedIds)
                ->update(['is_sale' => false, 'sale_date' => null, 'sale_voucher_id' => null]);
        }

        BarcodedItemVoucherLink::where('company_id', $company->id)
            ->where('voucher_id', $voucher->id)
            ->update(['is_deleted' => true]);
    }

    private function resolveVoucherLedgerId(Company $company, string $type, $explicitId): ?int
    {
        if ($explicitId) {
            return (int) $explicitId;
        }

        $targetName = match ($type) {
            'Sales' => 'Sales',
            'Purchase' => 'Purchase',
            'Payment', 'Receipt' => 'Cash',
            'Sale Return' => 'Sale Return',
            'Purchase Return' => 'Purchase Return',
            default => 'Sales',
        };

        return Ledger::where('company_id', $company->id)
            ->where('name', $targetName)
            ->where('is_deleted', false)
            ->value('id');
    }

    public function recalculateCompanyBalances(Company $company): void
    {
        // Fast single-query bulk balance recalculation on PostgreSQL
        DB::statement("
            UPDATE ledgers l
            SET
                current_balance_currency1 = l.opening_balance_currency1 + COALESCE(ve.s1, 0),
                current_balance_currency2 = l.opening_balance_currency2 + COALESCE(ve.s2, 0),
                current_balance_currency3 = l.opening_balance_currency3 + COALESCE(ve.s3, 0),
                updated_at = NOW()
            FROM (
                SELECT ledger_id,
                       SUM(amount_currency1) AS s1,
                       SUM(amount_currency2) AS s2,
                       SUM(amount_currency3) AS s3
                FROM voucher_entries
                WHERE company_id = ? AND is_deleted = false
                GROUP BY ledger_id
            ) ve
            WHERE l.company_id = ? AND l.is_deleted = false AND l.id = ve.ledger_id
        ", [$company->id, $company->id]);

        DB::statement("
            UPDATE ledgers l
            SET
                current_balance_currency1 = l.opening_balance_currency1,
                current_balance_currency2 = l.opening_balance_currency2,
                current_balance_currency3 = l.opening_balance_currency3,
                updated_at = NOW()
            WHERE l.company_id = ? AND l.is_deleted = false
              AND NOT EXISTS (
                  SELECT 1 FROM voucher_entries ve
                  WHERE ve.company_id = l.company_id AND ve.ledger_id = l.id AND ve.is_deleted = false
              )
        ", [$company->id]);
    }

    public function recalculateCompanyStock(Company $company): void
    {
        // Fast single-query bulk stock recalculation on PostgreSQL
        DB::statement("
            UPDATE items i
            SET
                gross_quantity = i.gross_opening_stock + COALESCE(vi.gq, 0),
                nett_quantity = i.nett_opening_stock + COALESCE(vi.gq, 0) + COALESCE(vi.lq, 0),
                updated_at = NOW()
            FROM (
                SELECT item_id,
                       SUM(quantity) AS gq,
                       SUM(less_quantity) AS lq
                FROM voucher_items
                WHERE company_id = ? AND is_deleted = false AND item_id IS NOT NULL
                GROUP BY item_id
            ) vi
            WHERE i.company_id = ? AND i.is_deleted = false AND i.is_group = false AND i.id = vi.item_id
        ", [$company->id, $company->id]);

        DB::statement("
            UPDATE items i
            SET
                gross_quantity = i.gross_opening_stock,
                nett_quantity = i.nett_opening_stock,
                updated_at = NOW()
            WHERE i.company_id = ? AND i.is_deleted = false AND i.is_group = false
              AND NOT EXISTS (
                  SELECT 1 FROM voucher_items vi
                  WHERE vi.company_id = i.company_id AND vi.item_id = i.id AND vi.is_deleted = false
              )
        ", [$company->id]);
    }
}
