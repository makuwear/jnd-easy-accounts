<?php

namespace App\Services;

use App\Models\Company;
use App\Models\Ledger;
use App\Models\Voucher;
use Carbon\Carbon;
use Symfony\Component\Process\Process;

class LedgerTallyService
{
    public function extractText(string $filePath, string $extensionOrMime): string
    {
        $ext = strtolower($extensionOrMime);
        $isPdf = $ext === 'pdf' || str_contains($ext, 'pdf');

        if ($isPdf) {
            $text = $this->runPdftotext($filePath);
            if (mb_strlen(preg_replace('/\s+/', '', $text)) >= 25) {
                return trim($text);
            }
            $phpPdfText = $this->runPhpPdfParser($filePath);
            if (mb_strlen(preg_replace('/\s+/', '', $phpPdfText)) >= 25) {
                return trim($phpPdfText);
            }
            $ocrPdf = trim($this->ocrPdfPages($filePath));
            if ($ocrPdf !== '') {
                return $ocrPdf;
            }

            return trim($this->runRemoteOcr($filePath, 'application/pdf'));
        }

        $localOcr = trim($this->ocrImage($filePath));

        return $localOcr !== '' ? $localOcr : trim($this->runRemoteOcr($filePath, 'image/png'));
    }

    private function runPhpPdfParser(string $pdfPath): string
    {
        try {
            if (! class_exists(\Smalot\PdfParser\Parser::class)) {
                return '';
            }
            $parser = new \Smalot\PdfParser\Parser();
            $pdf = $parser->parseFile($pdfPath);

            return (string) $pdf->getText();
        } catch (\Throwable) {
            return '';
        }
    }

    private function runRemoteOcr(string $filePath, string $mimeType): string
    {
        try {
            $apiKey = (string) env('OCR_SPACE_API_KEY', 'helloworld');
            $raw = @file_get_contents($filePath);
            if ($raw === false || strlen($raw) > 1024 * 1024) {
                return '';
            }
            $response = \Illuminate\Support\Facades\Http::timeout(25)
                ->asForm()
                ->withHeaders(['apikey' => $apiKey])
                ->post('https://api.ocr.space/parse/image', [
                    'base64Image' => 'data:'.$mimeType.';base64,'.base64_encode($raw),
                    'language' => 'eng',
                    'isTable' => 'true',
                    'OCREngine' => '2',
                ]);
            $json = $response->json();
            $results = $json['ParsedResults'] ?? [];
            $out = [];
            foreach ($results as $r) {
                if (! empty($r['ParsedText'])) {
                    $out[] = $r['ParsedText'];
                }
            }

            return implode("\n", $out);
        } catch (\Throwable) {
            return '';
        }
    }

    private function runPdftotext(string $pdfPath): string
    {
        try {
            $proc = new Process(['pdftotext', '-layout', '-nopgbrk', $pdfPath, '-']);
            $proc->setTimeout(25);
            $proc->run();

            return $proc->isSuccessful() ? $proc->getOutput() : '';
        } catch (\Throwable) {
            return '';
        }
    }

    private function ocrPdfPages(string $pdfPath): string
    {
        $prefix = sys_get_temp_dir().DIRECTORY_SEPARATOR.uniqid('tally_pdf_', true);
        try {
            $proc = new Process(['pdftoppm', '-png', '-r', '160', '-f', '1', '-l', '8', $pdfPath, $prefix]);
            $proc->setTimeout(45);
            $proc->run();
            $files = glob($prefix.'-*.png') ?: [];
            sort($files);
            $chunks = [];
            foreach ($files as $img) {
                $chunks[] = $this->runTesseract($img);
            }

            return implode("\n", array_filter($chunks));
        } catch (\Throwable) {
            return '';
        } finally {
            foreach (glob($prefix.'-*.png') ?: [] as $img) {
                @unlink($img);
            }
        }
    }

    private function ocrImage(string $imagePath): string
    {
        $tmpPng = sys_get_temp_dir().DIRECTORY_SEPARATOR.uniqid('tally_img_', true).'.png';
        $targetPath = $imagePath;
        try {
            $raw = @file_get_contents($imagePath);
            if ($raw !== false && function_exists('imagecreatefromstring')) {
                $im = @imagecreatefromstring($raw);
                if ($im) {
                    $w = imagesx($im);
                    $h = imagesy($im);
                    // Upscale only tiny images (<600px) and cap huge camera photos at 2200px
                    $scale = 1.0;
                    if ($w > 0 && $w < 600) {
                        $scale = min(2.0, 1200 / $w);
                    } elseif ($w > 2200) {
                        $scale = 2200 / $w;
                    }
                    if (abs($scale - 1.0) > 0.05) {
                        $nw = max(1, (int) round($w * $scale));
                        $nh = max(1, (int) round($h * $scale));
                        $resized = imagecreatetruecolor($nw, $nh);
                        imagecopyresampled($resized, $im, 0, 0, 0, 0, $nw, $nh, $w, $h);
                        imagedestroy($im);
                        $im = $resized;
                    }
                    imagefilter($im, IMG_FILTER_GRAYSCALE);
                    if (imagepng($im, $tmpPng)) {
                        $targetPath = $tmpPng;
                    }
                    imagedestroy($im);
                }
            }

            return $this->runTesseract($targetPath);
        } catch (\Throwable) {
            return '';
        } finally {
            if (file_exists($tmpPng)) {
                @unlink($tmpPng);
            }
        }
    }

    private function runTesseract(string $imgPath): string
    {
        try {
            $proc = new Process(['tesseract', $imgPath, 'stdout', '-l', 'eng', '--psm', '6']);
            $proc->setTimeout(35);
            $proc->run();

            return $proc->isSuccessful() ? $proc->getOutput() : '';
        } catch (\Throwable) {
            return '';
        }
    }

    public function parseEntriesFromText(string $rawText, ?string $fromDate = null, ?string $toDate = null): array
    {
        $lines = preg_split('/\r\n|\r|\n/', $rawText) ?: [];
        $entries = [];

        $from = $fromDate ? Carbon::parse($fromDate)->startOfDay() : null;
        $to = $toDate ? Carbon::parse($toDate)->endOfDay() : null;

        foreach ($lines as $rawLine) {
            $line = trim(preg_replace('/\s+/', ' ', $rawLine));
            if ($line === '' || mb_strlen($line) < 6) {
                continue;
            }
            if (preg_match('/^(opening\s+balance|closing\s+balance|grand\s+total|total\b|page\s+\d+|date\s+.*(amount|debit|credit|rate|weight))/i', $line)) {
                continue;
            }

            $parsedDate = $this->extractDate($line);
            if (! $parsedDate) {
                continue;
            }

            if ($from && $parsedDate->lt($from)) {
                continue;
            }
            if ($to && $parsedDate->gt($to)) {
                continue;
            }

            $dateStr = $parsedDate->format('Y-m-d');
            // Strip date substring so numbers in the date aren't mistaken for amounts
            $rest = $this->stripFirstDate($line);

            // Detect side (Debit / Credit)
            $side = 'Unknown';
            if (preg_match('/\b(dr|debit|sales|sale|payment|paid|purchase\s*return)\b/i', $rest)) {
                $side = 'Debit';
            } elseif (preg_match('/\b(cr|credit|receipt|recd|received|purchase|sale\s*return)\b/i', $rest)) {
                $side = 'Credit';
            } elseif (preg_match('/(^|\s)-\s*[\d,.]+/', $rest)) {
                $side = 'Debit';
            } elseif (preg_match('/(^|\s)\+\s*[\d,.]+/', $rest)) {
                $side = 'Credit';
            }

            // Detect voucher/invoice ref
            $voucherNo = null;
            if (preg_match('/#?([A-Z]{2,5}-\d{2,6}|\bINV[- ]?\d+\b)/i', $rest, $m)) {
                $voucherNo = strtoupper($m[1]);
            }

            // Normalize common OCR digit misreads next to unit suffixes (e.g. 12.50egm -> 12.500gm)
            $restNorm = preg_replace('/(\d[\d,]*\.\d*)[eEoO](\s*(?:gm|gms|g\b|kg\b))/i', '${1}0${2}', $rest) ?? $rest;

            // Extract explicit Weight (e.g., "12.500 gm", "12.5g", "wt: 12.500", "12.500 kg")
            $weight = 0.0;
            if (preg_match('/(?:wt[:\s]*|weight[:\s]*)(\d[\d,]*\.?\d*)\s*(?:gm|gms|g|kg|pcs)?/i', $restNorm, $wm)) {
                $weight = $this->parseNumber($wm[1]);
                $rest = $this->removeMatchOnce($restNorm, $wm[0]);
            } elseif (preg_match('/(\d[\d,]*\.?\d*)\s*(?:gm|gms|g\b|kg\b)/i', $restNorm, $wm)) {
                $weight = $this->parseNumber($wm[1]);
                $rest = $this->removeMatchOnce($restNorm, $wm[0]);
            }

            // Extract explicit Rate (e.g., "@ 7200", "rate 7200", "7200/g")
            $rate = 0.0;
            if (preg_match('/(?:@|rate[:\s]*)\s*(?:₹|rs\.?|inr|\$)?\s*(\d[\d,]*\.?\d*)/i', $rest, $rm)) {
                $rate = $this->parseNumber($rm[1]);
                $rest = $this->removeMatchOnce($rest, $rm[0]);
            } elseif (preg_match('/(\d[\d,]*\.?\d*)\s*\/\s*(?:gm|g|kg|pc)/i', $rest, $rm)) {
                $rate = $this->parseNumber($rm[1]);
                $rest = $this->removeMatchOnce($rest, $rm[0]);
            }

            // Collect remaining numbers to identify Cash / Weight / Rate when unmarked
            preg_match_all('/(?<![A-Z0-9-])(?:₹|rs\.?|inr|\$)?\s*([+-]?\d[\d,]*(?:\.\d{1,4})?)(?![A-Z0-9-])/i', $rest, $numMatches);
            $nums = [];
            foreach ($numMatches[1] ?? [] as $rawNum) {
                $val = $this->parseNumber($rawNum);
                if ($val !== 0.0) {
                    $nums[] = abs($val);
                }
            }

            $cash = 0.0;
            if (count($nums) === 1) {
                $cash = $nums[0];
            } elseif (count($nums) >= 2) {
                if ($weight == 0.0 && $rate == 0.0 && count($nums) >= 3) {
                    // Assume tabular order: Weight, Rate, Cash (or Cash is last non-balance / largest)
                    $weight = $nums[0];
                    $rate = $nums[1];
                    $cash = $nums[2];
                } elseif ($weight > 0.0 && $rate == 0.0 && count($nums) >= 2) {
                    $rate = $nums[0];
                    $cash = $nums[1];
                } else {
                    $cash = $nums[count($nums) - 1];
                }
            }

            if ($weight == 0.0 && $cash == 0.0 && $rate == 0.0) {
                continue;
            }

            // Clean narration
            $narration = trim(preg_replace('/\b(dr|cr|debit|credit)\b/i', '', $rest));
            $narration = trim(preg_replace('/\s+/', ' ', $narration), " |-:\t");

            $entries[] = [
                'row_index' => count($entries) + 1,
                'date' => $dateStr,
                'voucher_no' => $voucherNo,
                'weight' => round($weight, 4),
                'rate' => round($rate, 2),
                'cash' => round($cash, 2),
                'side' => $side,
                'narration' => mb_substr($narration, 0, 140),
                'raw_line' => $line,
            ];
        }

        return $entries;
    }

    public function loadOurEntries(Company $company, Ledger $ledger, ?string $fromDate, ?string $toDate): array
    {
        $query = Voucher::with(['items', 'bhavEntries', 'notes'])
            ->where('company_id', $company->id)
            ->where('is_deleted', false)
            ->where(function ($q) use ($ledger) {
                $q->where('party_ledger_id', $ledger->id)
                    ->orWhere('voucher_ledger_id', $ledger->id);
            });

        if ($fromDate) {
            $query->where('voucher_date', '>=', Carbon::parse($fromDate)->startOfDay());
        }
        if ($toDate) {
            $query->where('voucher_date', '<=', Carbon::parse($toDate)->endOfDay());
        }

        $vouchers = $query->orderBy('voucher_date')->orderBy('id')->get();
        $out = [];

        foreach ($vouchers as $v) {
            $totalWeight = 0.0;
            $weightedRateSum = 0.0;
            $itemNames = [];

            foreach ($v->items as $it) {
                $q = abs((float) $it->quantity);
                $r = abs((float) $it->rate1);
                $totalWeight += $q;
                $weightedRateSum += ($q > 0 ? $q * $r : $r);
                if (! empty($it->item_name)) {
                    $itemNames[] = $it->item_name;
                }
            }

            $rate = 0.0;
            if ($totalWeight > 0) {
                $rate = $weightedRateSum / $totalWeight;
            } elseif ($v->items->isNotEmpty()) {
                $rate = abs((float) $v->items->first()->rate1);
            }

            $isDebitParty = in_array($v->type, ['Sales', 'Payment', 'Purchase Return'], true);
            $side = $isDebitParty ? 'Debit' : 'Credit';
            if ((int) $v->party_ledger_id !== (int) $ledger->id && (int) $v->voucher_ledger_id === (int) $ledger->id) {
                $side = $isDebitParty ? 'Credit' : 'Debit';
            }

            $out[] = [
                'voucher_id' => $v->id,
                'date' => $v->voucher_date ? $v->voucher_date->format('Y-m-d') : '',
                'type' => $v->type,
                'voucher_no' => $v->voucher_number,
                'weight' => round($totalWeight, 4),
                'rate' => round($rate, 2),
                'cash' => round(abs((float) $v->amount_currency1), 2),
                'side' => $side,
                'narration' => trim(implode(', ', $itemNames).' '.($v->narration ?? '')),
            ];
        }

        return $out;
    }

    public function reconcile(array $ourEntries, array $clientEntries, Ledger $ledger): array
    {
        $candidates = [];
        foreach ($ourEntries as $oi => $o) {
            foreach ($clientEntries as $ci => $c) {
                $score = $this->pairScore($o, $c);
                if ($score >= 40) {
                    $candidates[] = ['oi' => $oi, 'ci' => $ci, 'score' => $score];
                }
            }
        }

        usort($candidates, fn ($a, $b) => $b['score'] <=> $a['score']);

        $usedOur = [];
        $usedClient = [];
        $matched = [];
        $differences = [];

        foreach ($candidates as $cand) {
            $oi = $cand['oi'];
            $ci = $cand['ci'];
            if (isset($usedOur[$oi]) || isset($usedClient[$ci])) {
                continue;
            }
            $usedOur[$oi] = true;
            $usedClient[$ci] = true;

            $o = $ourEntries[$oi];
            $c = $clientEntries[$ci];

            $reasons = [];
            if (($o['date'] ?? '') !== ($c['date'] ?? '')) {
                $reasons[] = "Date ({$o['date']} vs {$c['date']})";
            }

            $wtDiff = round((float) ($o['weight'] ?? 0) - (float) ($c['weight'] ?? 0), 4);
            if (((float) ($o['weight'] ?? 0) > 0 || (float) ($c['weight'] ?? 0) > 0) && abs($wtDiff) > 0.01) {
                $reasons[] = sprintf('Weight (%.3f vs %.3f | Δ %+.3f)', $o['weight'], $c['weight'], $wtDiff);
            }

            $rateDiff = round((float) ($o['rate'] ?? 0) - (float) ($c['rate'] ?? 0), 2);
            if (((float) ($o['rate'] ?? 0) > 0 && (float) ($c['rate'] ?? 0) > 0) && abs($rateDiff) > 1.0) {
                $reasons[] = sprintf('Rate (%.2f vs %.2f | Δ %+.2f)', $o['rate'], $c['rate'], $rateDiff);
            }

            $cashDiff = round((float) ($o['cash'] ?? 0) - (float) ($c['cash'] ?? 0), 2);
            if (abs($cashDiff) > 1.0) {
                $reasons[] = sprintf('Cash (%.2f vs %.2f | Δ %+.2f)', $o['cash'], $c['cash'], $cashDiff);
            }

            if (empty($reasons)) {
                $matched[] = [
                    'our' => $o,
                    'client' => $c,
                    'score' => $cand['score'],
                ];
            } else {
                $differences[] = [
                    'our' => $o,
                    'client' => $c,
                    'score' => $cand['score'],
                    'reasons' => $reasons,
                    'weight_diff' => $wtDiff,
                    'rate_diff' => $rateDiff,
                    'cash_diff' => $cashDiff,
                ];
            }
        }

        $missingInClient = [];
        foreach ($ourEntries as $oi => $o) {
            if (! isset($usedOur[$oi])) {
                $missingInClient[] = $o;
            }
        }

        $missingInOurs = [];
        foreach ($clientEntries as $ci => $c) {
            if (! isset($usedClient[$ci])) {
                $missingInOurs[] = $c;
            }
        }

        $ourCash = array_sum(array_map(fn ($e) => (float) ($e['cash'] ?? 0), $ourEntries));
        $clientCash = array_sum(array_map(fn ($e) => (float) ($e['cash'] ?? 0), $clientEntries));
        $ourWt = array_sum(array_map(fn ($e) => (float) ($e['weight'] ?? 0), $ourEntries));
        $clientWt = array_sum(array_map(fn ($e) => (float) ($e['weight'] ?? 0), $clientEntries));

        return [
            'ledger_id' => $ledger->id,
            'ledger_name' => $ledger->name,
            'summary' => [
                'our_count' => count($ourEntries),
                'client_count' => count($clientEntries),
                'matched_count' => count($matched),
                'difference_count' => count($differences),
                'missing_in_client_count' => count($missingInClient),
                'missing_in_ours_count' => count($missingInOurs),
                'our_total_cash' => round($ourCash, 2),
                'client_total_cash' => round($clientCash, 2),
                'cash_difference' => round($ourCash - $clientCash, 2),
                'our_total_weight' => round($ourWt, 4),
                'client_total_weight' => round($clientWt, 4),
                'weight_difference' => round($ourWt - $clientWt, 4),
                'is_fully_tallied' => empty($differences) && empty($missingInClient) && empty($missingInOurs),
            ],
            'differences' => $differences,
            'missing_in_client' => $missingInClient,
            'missing_in_ours' => $missingInOurs,
            'matched' => $matched,
        ];
    }

    private function pairScore(array $o, array $c): int
    {
        $score = 0;

        try {
            $d1 = Carbon::parse($o['date']);
            $d2 = Carbon::parse($c['date']);
            $days = abs($d1->diffInDays($d2));
            if ($days === 0) {
                $score += 40;
            } elseif ($days <= 3) {
                $score += 22;
            } elseif ($days <= 7) {
                $score += 10;
            }
        } catch (\Throwable) {
        }

        $c1 = (float) ($o['cash'] ?? 0);
        $c2 = (float) ($c['cash'] ?? 0);
        if ($c1 > 0 || $c2 > 0) {
            if (abs($c1 - $c2) <= 1.0) {
                $score += 38;
            } elseif (max($c1, $c2) > 0 && abs($c1 - $c2) / max($c1, $c2) <= 0.08) {
                $score += 20;
            }
        }

        $w1 = (float) ($o['weight'] ?? 0);
        $w2 = (float) ($c['weight'] ?? 0);
        if ($w1 > 0 && $w2 > 0) {
            if (abs($w1 - $w2) <= 0.01) {
                $score += 26;
            } elseif (abs($w1 - $w2) / max($w1, $w2) <= 0.08) {
                $score += 14;
            }
        }

        $r1 = (float) ($o['rate'] ?? 0);
        $r2 = (float) ($c['rate'] ?? 0);
        if ($r1 > 0 && $r2 > 0) {
            if (abs($r1 - $r2) <= 1.0) {
                $score += 14;
            } elseif (abs($r1 - $r2) / max($r1, $r2) <= 0.05) {
                $score += 7;
            }
        }

        if (! empty($o['voucher_no']) && ! empty($c['voucher_no']) && strcasecmp($o['voucher_no'], $c['voucher_no']) === 0) {
            $score += 25;
        }

        return $score;
    }

    private function extractDate(string $line): ?Carbon
    {
        $patterns = [
            '/\b(\d{4}[-\/]\d{1,2}[-\/]\d{1,2})\b/',
            '/\b(\d{1,2}[-\/\.]\d{1,2}[-\/\.]\d{2,4})\b/',
            '/\b(\d{1,2}[-\s]+(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*[-\s,]+\d{2,4})\b/i',
        ];
        foreach ($patterns as $pat) {
            if (preg_match($pat, $line, $m)) {
                $raw = str_replace('.', '/', $m[1]);
                try {
                    if (preg_match('/^\d{1,2}[-\/]\d{1,2}[-\/]\d{2,4}$/', $raw)) {
                        $normalized = str_replace('-', '/', $raw);
                        $parts = explode('/', $normalized);
                        if (strlen($parts[2]) === 2) {
                            $parts[2] = '20'.$parts[2];
                        }
                        if ((int) $parts[1] <= 12) {
                            return Carbon::createFromFormat('d/m/Y', implode('/', $parts))->startOfDay();
                        }

                        return Carbon::createFromFormat('m/d/Y', implode('/', $parts))->startOfDay();
                    }

                    return Carbon::parse($raw)->startOfDay();
                } catch (\Throwable) {
                }
            }
        }

        return null;
    }

    private function stripFirstDate(string $line): string
    {
        $patterns = [
            '/\b\d{4}[-\/]\d{1,2}[-\/]\d{1,2}\b/',
            '/\b\d{1,2}[-\/\.]\d{1,2}[-\/\.]\d{2,4}\b/',
            '/\b\d{1,2}[-\s]+(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*[-\s,]+\d{2,4}\b/i',
        ];
        foreach ($patterns as $pat) {
            $replaced = preg_replace($pat, ' ', $line, 1, $count);
            if ($count > 0 && is_string($replaced)) {
                return $replaced;
            }
        }

        return $line;
    }

    private function parseNumber(string $raw): float
    {
        $clean = str_replace([',', ' '], '', trim($raw));

        return is_numeric($clean) ? (float) $clean : 0.0;
    }

    private function removeMatchOnce(string $text, string $needle): string
    {
        $pos = strpos($text, $needle);
        if ($pos === false) {
            return $text;
        }

        return substr_replace($text, ' ', $pos, strlen($needle));
    }
}
