<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Company;
use App\Models\Ledger;
use App\Services\PdfExportService;
use App\Services\ReportQueryService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ReportController extends Controller
{
    public function daySummary(Request $request, ReportQueryService $reports): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');

        return response()->json($reports->daySummary($company, $request->all()));
    }

    public function book(Request $request, string $bookType, ReportQueryService $reports): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $mapped = match ($bookType) {
            'cash' => 'Cash',
            'bank' => 'Bank',
            'sales' => 'Sales',
            'purchase' => 'Purchase',
            'sale-return' => 'Sale Return',
            'purchase-return' => 'Purchase Return',
            default => 'All',
        };

        return response()->json($reports->bookReport($company, $mapped, $request->all()));
    }

    public function ledgerStatement(Request $request, int $ledgerId, ReportQueryService $reports): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $ledger = Ledger::where('company_id', $company->id)->where('id', $ledgerId)->where('is_deleted', false)->firstOrFail();

        return response()->json($reports->ledgerStatement($company, $ledger, $request->all()));
    }

    public function stockRegister(Request $request, ReportQueryService $reports): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');

        return response()->json($reports->stockRegister($company));
    }

    public function bhavBook(Request $request, ReportQueryService $reports): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');

        return response()->json($reports->bhavBook($company, $request->all()));
    }

    public function gst(Request $request, ReportQueryService $reports): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');

        return response()->json($reports->gstReport($company, $request->all()));
    }

    public function barcodedReport(Request $request, ReportQueryService $reports): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');

        return response()->json($reports->barcodedItemReport($company, $request->all()));
    }

    public function exportPdf(Request $request, ReportQueryService $reports, PdfExportService $pdf)
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $reportType = $request->query('type', 'day-summary');
        $summary = $reports->daySummary($company, $request->all());

        $headers = ['Date', 'Type', 'Voucher No', 'Party', 'Amount'];
        $rows = [];
        foreach ($summary['vouchers'] as $v) {
            $rows[] = [
                $v->voucher_date?->format('Y-m-d'),
                $v->type,
                $v->voucher_number,
                $v->partyLedger?->name ?? '-',
                $company->currency_symbol.' '.number_format((float) $v->amount_currency1, $company->decimal_precision),
            ];
        }

        return $pdf->reportPdf($company, strtoupper($reportType).' REPORT', $headers, $rows)
            ->download("{$reportType}_report.pdf");
    }
}
