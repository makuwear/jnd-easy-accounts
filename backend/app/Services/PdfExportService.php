<?php

namespace App\Services;

use App\Models\Company;
use App\Models\Configuration;
use App\Models\Voucher;
use Barryvdh\DomPDF\Facade\Pdf;

class PdfExportService
{
    public function voucherPdf(Company $company, Voucher $voucher)
    {
        $voucher->load(['partyLedger', 'voucherLedger', 'items', 'bhavEntries', 'notes']);
        $multiplier = (float) (Configuration::where('company_id', $company->id)->where('name', 'MultiplierInPrint')->value('value') ?? 1);
        if ($multiplier <= 0) {
            $multiplier = 1;
        }

        return Pdf::loadView('pdf.voucher', [
            'company' => $company,
            'voucher' => $voucher,
            'multiplier' => $multiplier,
        ]);
    }

    public function reportPdf(Company $company, string $title, array $headers, array $rows)
    {
        return Pdf::loadView('pdf.report', [
            'company' => $company,
            'title' => $title,
            'headers' => $headers,
            'rows' => $rows,
        ]);
    }
}
