<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Attachment;
use App\Models\BhavEntry;
use App\Models\Company;
use App\Models\Voucher;
use App\Services\GoogleDriveStorageService;
use App\Services\PdfExportService;
use App\Services\VoucherPostingService;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class VoucherController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $query = Voucher::with(['partyLedger', 'voucherLedger', 'items', 'bhavEntries', 'notes', 'attachments', 'boxes.box'])
            ->where('company_id', $company->id)
            ->where('is_deleted', false);

        if ($type = $request->query('type')) {
            if ($type !== 'ALL') {
                $query->where('type', $type);
            }
        }
        if ($partyId = $request->query('party_ledger_id')) {
            $query->where('party_ledger_id', $partyId);
        }
        if ($from = $request->query('from_date')) {
            $query->where('voucher_date', '>=', Carbon::parse($from)->startOfDay());
        }
        if ($to = $request->query('to_date')) {
            $query->where('voucher_date', '<=', Carbon::parse($to)->endOfDay());
        }
        if (($freeze = $request->query('freeze')) && $freeze !== 'all') {
            $query->where('is_freeze', $freeze === 'freezed');
        }

        return response()->json([
            'vouchers' => $query->orderByDesc('voucher_date')->orderByDesc('id')->paginate(50),
        ]);
    }

    public function store(Request $request, VoucherPostingService $posting): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $data = $request->validate([
            'type' => 'required|in:Sales,Purchase,Payment,Receipt,Sale Return,Purchase Return,Bhav,Transfer',
            'voucher_number' => 'nullable|string|max:40',
            'voucher_date' => 'required|date',
            'party_ledger_id' => 'required|integer',
            'voucher_ledger_id' => 'nullable|integer',
            'amount_currency1' => 'nullable|numeric',
            'amount_currency2' => 'nullable|numeric',
            'amount_currency3' => 'nullable|numeric',
            'tax_mode' => 'nullable|string|max:40',
            'tax_type' => 'nullable|string|max:30',
            'discount_percent' => 'nullable|numeric',
            'discount_amount' => 'nullable|numeric',
            'receipt_payment_type' => 'nullable|string|max:40',
            'receipt_payment_amount' => 'nullable|numeric',
            'narration' => 'nullable|string',
            'items' => 'nullable|array',
            'bhav' => 'nullable|array',
            'note' => 'nullable|string',
            'box_ids' => 'nullable|array',
            'barcoded_item_ids' => 'nullable|array',
            'cgst_amount' => 'nullable|numeric',
            'sgst_amount' => 'nullable|numeric',
            'igst_amount' => 'nullable|numeric',
        ]);

        $voucher = $posting->saveVoucher($company, $data);

        return response()->json(['voucher' => $voucher], 201);
    }

    public function show(Request $request, int $id): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $voucher = Voucher::with(['partyLedger', 'voucherLedger', 'items', 'entries.ledger', 'bhavEntries', 'notes', 'attachments', 'boxes.box'])
            ->where('company_id', $company->id)
            ->where('id', $id)
            ->where('is_deleted', false)
            ->firstOrFail();

        return response()->json(['voucher' => $voucher]);
    }

    public function update(Request $request, int $id, VoucherPostingService $posting): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $existing = Voucher::where('company_id', $company->id)->where('id', $id)->where('is_deleted', false)->firstOrFail();

        if ($existing->is_freeze) {
            return response()->json(['message' => 'This voucher is freezed and cannot be edited.'], 422);
        }

        $data = $request->validate([
            'type' => 'required|in:Sales,Purchase,Payment,Receipt,Sale Return,Purchase Return,Bhav,Transfer',
            'voucher_number' => 'nullable|string|max:40',
            'voucher_date' => 'required|date',
            'party_ledger_id' => 'required|integer',
            'voucher_ledger_id' => 'nullable|integer',
            'amount_currency1' => 'nullable|numeric',
            'amount_currency2' => 'nullable|numeric',
            'amount_currency3' => 'nullable|numeric',
            'tax_mode' => 'nullable|string|max:40',
            'tax_type' => 'nullable|string|max:30',
            'discount_percent' => 'nullable|numeric',
            'discount_amount' => 'nullable|numeric',
            'receipt_payment_type' => 'nullable|string|max:40',
            'receipt_payment_amount' => 'nullable|numeric',
            'narration' => 'nullable|string',
            'items' => 'nullable|array',
            'bhav' => 'nullable|array',
            'note' => 'nullable|string',
            'box_ids' => 'nullable|array',
            'barcoded_item_ids' => 'nullable|array',
            'cgst_amount' => 'nullable|numeric',
            'sgst_amount' => 'nullable|numeric',
            'igst_amount' => 'nullable|numeric',
        ]);

        $voucher = $posting->saveVoucher($company, $data, $existing);

        return response()->json(['voucher' => $voucher]);
    }

    public function destroy(Request $request, int $id, VoucherPostingService $posting): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $voucher = Voucher::where('company_id', $company->id)->where('id', $id)->where('is_deleted', false)->firstOrFail();

        if ($voucher->is_freeze) {
            return response()->json(['message' => 'Freezed voucher cannot be deleted.'], 422);
        }

        $posting->deleteVoucher($company, $voucher);

        return response()->json(['message' => 'Voucher deleted.']);
    }

    public function toggleFreeze(Request $request, int $id): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $voucher = Voucher::where('company_id', $company->id)->where('id', $id)->where('is_deleted', false)->firstOrFail();

        $next = ! $voucher->is_freeze;
        $voucher->update([
            'is_freeze' => $next,
            'freeze_date' => $next ? now() : null,
            'freeze_in' => $next ? 'Manual' : null,
        ]);

        return response()->json(['voucher' => $voucher->fresh()]);
    }

    public function uploadAttachment(Request $request, int $id, GoogleDriveStorageService $drive): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $voucher = Voucher::where('company_id', $company->id)->where('id', $id)->where('is_deleted', false)->firstOrFail();
        $request->validate(['file' => 'required|file|max:15360']);

        $file = $request->file('file');
        $res = $drive->uploadContent(
            "voucher_{$voucher->id}_".$file->getClientOriginalName(),
            file_get_contents($file->getRealPath()),
            $file->getMimeType() ?: 'application/octet-stream',
            "company_{$company->id}/vouchers/{$voucher->id}"
        );

        $attachment = Attachment::create([
            'company_id' => $company->id,
            'voucher_id' => $voucher->id,
            'file_name' => $file->getClientOriginalName(),
            'mime_type' => $file->getMimeType(),
            'size_bytes' => $file->getSize() ?: 0,
            'drive_file_id' => $res['drive_file_id'],
            'drive_web_view_link' => $res['web_view_link'],
            'local_path' => $res['local_path'],
            'uploaded_by' => $request->user()->id,
        ]);

        return response()->json(['attachment' => $attachment, 'storage' => $res], 201);
    }

    public function deleteAttachment(Request $request, int $attachmentId, GoogleDriveStorageService $drive): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $att = Attachment::where('company_id', $company->id)->where('id', $attachmentId)->where('is_deleted', false)->firstOrFail();
        $drive->deleteFile($att->drive_file_id, $att->local_path);
        $att->update(['is_deleted' => true]);

        return response()->json(['message' => 'Attachment deleted.']);
    }

    public function exportPdf(Request $request, int $id, PdfExportService $pdf)
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $voucher = Voucher::where('company_id', $company->id)->where('id', $id)->where('is_deleted', false)->firstOrFail();

        return $pdf->voucherPdf($company, $voucher)->download("voucher_{$voucher->voucher_number}.pdf");
    }

    // ---- Standalone Bhav CRUD ----
    public function bhavEntries(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $rows = BhavEntry::with('party')
            ->where('company_id', $company->id)
            ->where('is_deleted', false)
            ->orderByDesc('bhav_date')
            ->get();

        return response()->json(['bhav_entries' => $rows]);
    }

    public function storeBhav(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $data = $request->validate([
            'voucher_id' => 'nullable|integer',
            'party_account_id' => 'required|integer',
            'debit_amount1' => 'nullable|numeric',
            'debit_amount2' => 'nullable|numeric',
            'debit_amount3' => 'nullable|numeric',
            'credit_amount1' => 'nullable|numeric',
            'credit_amount2' => 'nullable|numeric',
            'credit_amount3' => 'nullable|numeric',
            'bhav_type' => 'required|string|max:40',
            'bhav_date' => 'required|date',
            'narration' => 'nullable|string',
        ]);

        $bhav = BhavEntry::create([
            'company_id' => $company->id,
            'voucher_id' => $data['voucher_id'] ?? null,
            'party_account_id' => $data['party_account_id'],
            'debit_amount1' => (float) ($data['debit_amount1'] ?? 0),
            'debit_amount2' => (float) ($data['debit_amount2'] ?? 0),
            'debit_amount3' => (float) ($data['debit_amount3'] ?? 0),
            'credit_amount1' => (float) ($data['credit_amount1'] ?? 0),
            'credit_amount2' => (float) ($data['credit_amount2'] ?? 0),
            'credit_amount3' => (float) ($data['credit_amount3'] ?? 0),
            'bhav_type' => $data['bhav_type'],
            'bhav_date' => $data['bhav_date'],
            'narration' => $data['narration'] ?? null,
        ]);

        return response()->json(['bhav_entry' => $bhav->load('party')], 201);
    }

    public function destroyBhav(Request $request, int $id): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        BhavEntry::where('company_id', $company->id)->where('id', $id)->update(['is_deleted' => true]);

        return response()->json(['message' => 'Bhav entry deleted.']);
    }
}
