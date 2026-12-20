<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Company;
use App\Models\Ledger;
use App\Models\TallyReport;
use App\Services\GoogleDriveStorageService;
use App\Services\LedgerTallyService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class TallyController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $rows = TallyReport::where('company_id', $company->id)
            ->where('is_deleted', false)
            ->orderByDesc('id')
            ->limit(30)
            ->get()
            ->map(fn ($r) => $this->formatReport($r, false));

        return response()->json(['reports' => $rows]);
    }

    public function show(Request $request, int $id): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $report = TallyReport::where('company_id', $company->id)
            ->where('id', $id)
            ->where('is_deleted', false)
            ->firstOrFail();

        return response()->json(['report' => $this->formatReport($report, true)]);
    }

    public function analyze(Request $request, LedgerTallyService $tally, GoogleDriveStorageService $drive): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $data = $request->validate([
            'ledger_id' => 'required|integer',
            'from_date' => 'nullable|date',
            'to_date' => 'nullable|date',
            'file' => 'nullable|file|max:15360',
            'manual_text' => 'nullable|string',
        ]);

        $ledger = Ledger::where('company_id', $company->id)
            ->where('id', $data['ledger_id'])
            ->where('is_deleted', false)
            ->firstOrFail();

        $fromDate = $data['from_date'] ?? null;
        $toDate = $data['to_date'] ?? null;
        $extractedText = trim((string) ($data['manual_text'] ?? ''));
        $fileName = 'pasted_text.txt';
        $mime = 'text/plain';
        $driveFileId = null;

        if ($request->hasFile('file')) {
            $file = $request->file('file');
            $fileName = $file->getClientOriginalName();
            $mime = $file->getClientMimeType() ?: 'application/octet-stream';
            $ext = strtolower($file->getClientOriginalExtension() ?: '');

            if (in_array($ext, ['txt', 'csv', 'tsv'], true)) {
                $extractedText = trim((string) @file_get_contents($file->getRealPath()));
            } else {
                $extractedText = $tally->extractText($file->getRealPath(), $ext ?: $mime);
            }

            if ($drive->isConfigured()) {
                try {
                    $folder = "company_{$company->id}_".preg_replace('/[^A-Za-z0-9_-]+/', '_', $company->name).'/tally';
                    $rawBytes = @file_get_contents($file->getRealPath());
                    if ($rawBytes !== false) {
                        $up = $drive->uploadContent(date('Ymd_His').'_'.$fileName, $rawBytes, $mime, $folder);
                        $driveFileId = $up['drive_file_id'];
                    }
                } catch (\Throwable) {
                }
            }
        }

        $clientEntries = $tally->parseEntriesFromText($extractedText, $fromDate, $toDate);
        $ourEntries = $tally->loadOurEntries($company, $ledger, $fromDate, $toDate);
        $result = $tally->reconcile($ourEntries, $clientEntries, $ledger);

        $report = TallyReport::create([
            'company_id' => $company->id,
            'user_id' => $request->user()?->id,
            'ledger_id' => $ledger->id,
            'ledger_name' => $ledger->name,
            'from_date' => $fromDate,
            'to_date' => $toDate,
            'source_file_name' => $fileName,
            'source_mime' => $mime,
            'drive_file_id' => $driveFileId,
            'extracted_text' => $extractedText,
            'client_entries_json' => json_encode($clientEntries),
            'our_entries_json' => json_encode($ourEntries),
            'result_json' => json_encode($result),
            'status' => 'completed',
        ]);

        $this->exportReportToDrive($company, $report, $result, $drive);

        return response()->json(['report' => $this->formatReport($report, true)], 201);
    }

    public function retally(Request $request, int $id, LedgerTallyService $tally, GoogleDriveStorageService $drive): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $report = TallyReport::where('company_id', $company->id)
            ->where('id', $id)
            ->where('is_deleted', false)
            ->firstOrFail();

        $data = $request->validate([
            'from_date' => 'nullable|date',
            'to_date' => 'nullable|date',
            'client_entries' => 'nullable|array',
            'raw_text' => 'nullable|string',
        ]);

        $ledger = Ledger::where('company_id', $company->id)->where('id', $report->ledger_id)->firstOrFail();
        $fromDate = $data['from_date'] ?? ($report->from_date?->format('Y-m-d'));
        $toDate = $data['to_date'] ?? ($report->to_date?->format('Y-m-d'));

        if (isset($data['client_entries'])) {
            $clientEntries = $data['client_entries'];
        } elseif (isset($data['raw_text'])) {
            $report->extracted_text = $data['raw_text'];
            $clientEntries = $tally->parseEntriesFromText($data['raw_text'], $fromDate, $toDate);
        } else {
            $clientEntries = $tally->parseEntriesFromText((string) $report->extracted_text, $fromDate, $toDate);
        }

        $ourEntries = $tally->loadOurEntries($company, $ledger, $fromDate, $toDate);
        $result = $tally->reconcile($ourEntries, $clientEntries, $ledger);

        $report->update([
            'from_date' => $fromDate,
            'to_date' => $toDate,
            'extracted_text' => $report->extracted_text,
            'client_entries_json' => json_encode($clientEntries),
            'our_entries_json' => json_encode($ourEntries),
            'result_json' => json_encode($result),
        ]);

        $this->exportReportToDrive($company, $report, $result, $drive);

        return response()->json(['report' => $this->formatReport($report->fresh(), true)]);
    }

    public function destroy(Request $request, int $id): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        TallyReport::where('company_id', $company->id)->where('id', $id)->update(['is_deleted' => true]);

        return response()->json(['message' => 'Tally report deleted.']);
    }

    private function exportReportToDrive(Company $company, TallyReport $report, array $result, GoogleDriveStorageService $drive): void
    {
        if (! $drive->isConfigured()) {
            return;
        }
        try {
            $folder = "company_{$company->id}_".preg_replace('/[^A-Za-z0-9_-]+/', '_', $company->name).'/tally';
            $drive->upsertContent(
                "tally_{$report->id}_{$report->ledger_name}.json",
                json_encode($result, JSON_PRETTY_PRINT),
                'application/json',
                $folder
            );
        } catch (\Throwable) {
        }
    }

    private function formatReport(TallyReport $r, bool $full): array
    {
        $result = json_decode((string) $r->result_json, true) ?: [];
        $payload = [
            'id' => $r->id,
            'company_id' => $r->company_id,
            'ledger_id' => $r->ledger_id,
            'ledger_name' => $r->ledger_name,
            'from_date' => $r->from_date?->format('Y-m-d'),
            'to_date' => $r->to_date?->format('Y-m-d'),
            'source_file_name' => $r->source_file_name,
            'source_mime' => $r->source_mime,
            'status' => $r->status,
            'summary' => $result['summary'] ?? [],
            'created_at' => $r->created_at?->toIso8601String(),
        ];

        if ($full) {
            $payload['extracted_text'] = $r->extracted_text;
            $payload['client_entries'] = json_decode((string) $r->client_entries_json, true) ?: [];
            $payload['our_entries'] = json_decode((string) $r->our_entries_json, true) ?: [];
            $payload['result'] = $result;
        }

        return $payload;
    }
}
