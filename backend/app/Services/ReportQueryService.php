<?php

namespace App\Services;

use App\Models\BarcodedItem;
use App\Models\BhavEntry;
use App\Models\Company;
use App\Models\Item;
use App\Models\Ledger;
use App\Models\Voucher;
use App\Models\VoucherEntry;
use Carbon\Carbon;

class ReportQueryService
{
    public function applyDateAndFreezeFilters($query, array $filters, string $dateCol = 'voucher_date')
    {
        if (! empty($filters['from_date'])) {
            $query->where($dateCol, '>=', Carbon::parse($filters['from_date'])->startOfDay());
        }
        if (! empty($filters['to_date'])) {
            $query->where($dateCol, '<=', Carbon::parse($filters['to_date'])->endOfDay());
        }
        if (isset($filters['freeze']) && $filters['freeze'] !== 'all') {
            if ($filters['freeze'] === 'freezed') {
                $query->where('is_freeze', true);
            } elseif ($filters['freeze'] === 'unfreezed') {
                $query->where('is_freeze', false);
            }
        }

        return $query;
    }

    public function daySummary(Company $company, array $filters): array
    {
        $query = Voucher::with(['partyLedger', 'voucherLedger'])
            ->where('company_id', $company->id)
            ->where('is_deleted', false);
        $this->applyDateAndFreezeFilters($query, $filters);

        $vouchers = $query->orderByDesc('voucher_date')->get();

        $totalDebit1 = 0.0;
        $totalCredit1 = 0.0;
        $byType = [];
        foreach ($vouchers as $v) {
            $isDebit = in_array($v->type, ['Sales', 'Payment', 'Purchase Return'], true);
            if ($isDebit) {
                $totalDebit1 += (float) $v->amount_currency1;
            } else {
                $totalCredit1 += (float) $v->amount_currency1;
            }
            $byType[$v->type] = ($byType[$v->type] ?? 0) + (float) $v->amount_currency1;
        }

        return [
            'vouchers' => $vouchers,
            'summary' => [
                'count' => $vouchers->count(),
                'total_debit' => round($totalDebit1, 3),
                'total_credit' => round($totalCredit1, 3),
                'by_type' => $byType,
            ],
        ];
    }

    public function bookReport(Company $company, string $bookType, array $filters): array
    {
        if (in_array($bookType, ['Cash', 'Bank'], true)) {
            $ledger = Ledger::where('company_id', $company->id)
                ->where('name', $bookType)
                ->where('is_deleted', false)
                ->first();

            if (! $ledger) {
                return ['opening_balance' => 0, 'closing_balance' => 0, 'rows' => [], 'total_receipt' => 0, 'total_payment' => 0];
            }

            return $this->ledgerStatement($company, $ledger, $filters);
        }

        $query = Voucher::with(['partyLedger', 'voucherLedger', 'items'])
            ->where('company_id', $company->id)
            ->where('is_deleted', false);

        if ($bookType !== 'All') {
            $query->where('type', $bookType);
        }

        $this->applyDateAndFreezeFilters($query, $filters);
        $rows = $query->orderByDesc('voucher_date')->get();

        return [
            'book_type' => $bookType,
            'count' => $rows->count(),
            'total_amount1' => round((float) $rows->sum('amount_currency1'), 3),
            'total_amount2' => round((float) $rows->sum('amount_currency2'), 3),
            'total_amount3' => round((float) $rows->sum('amount_currency3'), 3),
            'rows' => $rows,
        ];
    }

    public function ledgerStatement(Company $company, Ledger $ledger, array $filters): array
    {
        $opening1 = (float) $ledger->opening_balance_currency1;
        $opening2 = (float) $ledger->opening_balance_currency2;
        $opening3 = (float) $ledger->opening_balance_currency3;

        $baseQuery = VoucherEntry::query()
            ->join('vouchers', 'voucher_entries.voucher_id', '=', 'vouchers.id')
            ->where('voucher_entries.company_id', $company->id)
            ->where('voucher_entries.ledger_id', $ledger->id)
            ->where('voucher_entries.is_deleted', false)
            ->where('vouchers.is_deleted', false)
            ->select(
                'voucher_entries.*',
                'vouchers.type as voucher_type',
                'vouchers.voucher_number',
                'vouchers.voucher_date',
                'vouchers.narration',
                'vouchers.is_freeze',
                'vouchers.party_ledger_id',
                'vouchers.voucher_ledger_id'
            );

        if (! empty($filters['from_date'])) {
            $from = Carbon::parse($filters['from_date'])->startOfDay();
            $prior = (clone $baseQuery)->where('vouchers.voucher_date', '<', $from)
                ->selectRaw('COALESCE(SUM(voucher_entries.amount_currency1),0) as s1, COALESCE(SUM(voucher_entries.amount_currency2),0) as s2, COALESCE(SUM(voucher_entries.amount_currency3),0) as s3')
                ->first();
            if ($prior) {
                $opening1 += (float) $prior->s1;
                $opening2 += (float) $prior->s2;
                $opening3 += (float) $prior->s3;
            }
            $baseQuery->where('vouchers.voucher_date', '>=', $from);
        }

        if (! empty($filters['to_date'])) {
            $baseQuery->where('vouchers.voucher_date', '<=', Carbon::parse($filters['to_date'])->endOfDay());
        }

        if (isset($filters['freeze']) && $filters['freeze'] !== 'all') {
            $baseQuery->where('vouchers.is_freeze', $filters['freeze'] === 'freezed');
        }

        $entries = $baseQuery->orderBy('vouchers.voucher_date')->orderBy('vouchers.id')->get();
        $running1 = $opening1;
        $totalDebit = 0.0;
        $totalCredit = 0.0;
        $rows = [];

        foreach ($entries as $entry) {
            $amt1 = (float) $entry->amount_currency1;
            $running1 += $amt1;
            if ($amt1 < 0) {
                $totalDebit += abs($amt1);
            } else {
                $totalCredit += $amt1;
            }
            $rows[] = [
                'voucher_id' => $entry->voucher_id,
                'voucher_number' => $entry->voucher_number,
                'voucher_type' => $entry->voucher_type,
                'voucher_date' => $entry->voucher_date,
                'narration' => $entry->narration,
                'is_freeze' => (bool) $entry->is_freeze,
                'amount_currency1' => $amt1,
                'amount_currency2' => (float) $entry->amount_currency2,
                'amount_currency3' => (float) $entry->amount_currency3,
                'debit' => $amt1 < 0 ? abs($amt1) : 0,
                'credit' => $amt1 > 0 ? $amt1 : 0,
                'running_balance1' => round($running1, 3),
            ];
        }

        return [
            'ledger' => $ledger,
            'opening_balance' => round($opening1, 3),
            'opening_balance2' => round($opening2, 3),
            'opening_balance3' => round($opening3, 3),
            'total_debit' => round($totalDebit, 3),
            'total_credit' => round($totalCredit, 3),
            'closing_balance' => round($running1, 3),
            'rows' => $rows,
        ];
    }

    public function stockRegister(Company $company): array
    {
        $items = Item::where('company_id', $company->id)
            ->where('is_deleted', false)
            ->where('is_group', false)
            ->orderBy('name')
            ->get();

        $totalGross = (float) $items->sum('gross_quantity');
        $totalNett = (float) $items->sum('nett_quantity');
        $totalValue = $items->sum(fn ($i) => (float) $i->nett_quantity * (float) $i->price_currency1);

        return [
            'items' => $items,
            'total_gross_qty' => round($totalGross, 3),
            'total_nett_qty' => round($totalNett, 3),
            'total_value' => round($totalValue, 2),
        ];
    }

    public function bhavBook(Company $company, array $filters): array
    {
        $query = BhavEntry::with('party')
            ->where('company_id', $company->id)
            ->where('is_deleted', false);
        $this->applyDateAndFreezeFilters($query, $filters, 'bhav_date');
        $rows = $query->orderByDesc('bhav_date')->get();

        $saleRows = $rows->whereIn('bhav_type', ['Sales', 'Sale']);
        $buyRows = $rows->whereIn('bhav_type', ['Purchase', 'Buy']);

        return [
            'rows' => $rows->values(),
            'sale_summary' => [
                'debit_total' => round((float) $saleRows->sum('debit_amount1'), 3),
                'credit_total' => round((float) $saleRows->sum('credit_amount1'), 3),
            ],
            'buy_summary' => [
                'debit_total' => round((float) $buyRows->sum('debit_amount1'), 3),
                'credit_total' => round((float) $buyRows->sum('credit_amount1'), 3),
            ],
        ];
    }

    public function gstReport(Company $company, array $filters): array
    {
        $query = Voucher::with(['partyLedger', 'items'])
            ->where('company_id', $company->id)
            ->where('is_deleted', false)
            ->whereIn('type', ['Sales', 'Purchase', 'Sale Return', 'Purchase Return']);

        $this->applyDateAndFreezeFilters($query, $filters);
        $vouchers = $query->orderByDesc('voucher_date')->get();

        $cgst = [];
        $sgst = [];
        $igst = [];

        foreach ($vouchers as $v) {
            $row = [
                'voucher_id' => $v->id,
                'voucher_number' => $v->voucher_number,
                'type' => $v->type,
                'voucher_date' => $v->voucher_date,
                'party_name' => $v->partyLedger?->name ?? '-',
                'party_gstin' => $v->partyLedger?->gstin_no ?? '',
                'party_state' => $v->partyLedger?->state ?? '',
                'taxable_amount' => round((float) $v->taxable_amount, 2),
                'cgst_amount' => round((float) $v->cgst_amount, 2),
                'sgst_amount' => round((float) $v->sgst_amount, 2),
                'igst_amount' => round((float) $v->igst_amount, 2),
                'total_amount' => round((float) $v->amount_currency1, 2),
            ];
            if ((float) $v->cgst_amount > 0) {
                $cgst[] = $row;
            }
            if ((float) $v->sgst_amount > 0) {
                $sgst[] = $row;
            }
            if ((float) $v->igst_amount > 0) {
                $igst[] = $row;
            }
        }

        return [
            'cgst' => $cgst,
            'sgst' => $sgst,
            'igst' => $igst,
            'totals' => [
                'taxable' => round((float) $vouchers->sum('taxable_amount'), 2),
                'cgst' => round((float) $vouchers->sum('cgst_amount'), 2),
                'sgst' => round((float) $vouchers->sum('sgst_amount'), 2),
                'igst' => round((float) $vouchers->sum('igst_amount'), 2),
            ],
        ];
    }

    public function barcodedItemReport(Company $company, array $filters): array
    {
        $query = BarcodedItem::where('company_id', $company->id)->where('is_deleted', false);
        if (! empty($filters['status'])) {
            if ($filters['status'] === 'sold') {
                $query->where('is_sale', true);
            } elseif ($filters['status'] === 'in_stock') {
                $query->where('is_sale', false);
            }
        }
        $items = $query->orderByDesc('id')->get();

        return [
            'items' => $items,
            'count' => $items->count(),
            'total_gross_wt' => round((float) $items->sum('gross_wt'), 3),
            'total_stone_wt' => round((float) $items->sum('stone_wt'), 3),
            'total_net_wt' => round((float) $items->sum('net_wt'), 3),
        ];
    }
}
