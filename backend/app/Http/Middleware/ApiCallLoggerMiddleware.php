<?php

namespace App\Http\Middleware;

use App\Models\ApiCallLog;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\Response;

class ApiCallLoggerMiddleware
{
    private const MASKED_KEYS = [
        'password', 'password_confirmation', 'current_password', 'new_password',
        'pin', 'pin_hash', 'token', 'secret', 'authorization', 'razorpay_signature',
    ];

    public function handle(Request $request, Closure $next): Response
    {
        $start = microtime(true);
        $requestId = (string) Str::uuid();
        $request->attributes->set('request_id', $requestId);
        $sqlTrace = [];
        \Illuminate\Support\Facades\DB::listen(function ($query) use (&$sqlTrace) {
            if (count($sqlTrace) >= 20) {
                array_shift($sqlTrace);
            }
            $sqlTrace[] = $query->sql;
        });

        $response = $next($request);

        if (str_starts_with($request->path(), 'api/') || str_starts_with($request->path(), 'admin/')) {
            $statusCode = $response->getStatusCode();
            if ($statusCode === 200 && $request->path() === 'api/v1/sync/bootstrap') {
                $body = $response->getContent();
                if (is_string($body) && str_contains($body, '"unchanged":true')) {
                    $response->headers->set('X-Request-Id', $requestId);

                    return $response;
                }
            }
            try {
                $latencyMs = (int) round((microtime(true) - $start) * 1000);
                $user = $request->user();
                $companyId = $request->header('X-Company-Id')
                    ?? $request->route('company')
                    ?? $request->input('company_id');

                if (is_object($companyId) && isset($companyId->id)) {
                    $companyId = $companyId->id;
                }

                $payload = $this->maskSensitive($request->except(['file', 'logo', 'attachment', 'snapshot']));
                if ($request->has('snapshot')) {
                    $payload['snapshot'] = '[RESTORE_SNAPSHOT]';
                }
                if (isset($payload['operations']) && is_array($payload['operations']) && count($payload['operations']) > 10) {
                    $payload['operations'] = ['count' => count($payload['operations'])];
                }
                $headers = collect($request->headers->all())
                    ->only(['accept', 'content-type', 'x-company-id', 'x-app-version', 'x-device-model'])
                    ->toArray();

                $summary = null;
                $errorMsg = null;

                if ($statusCode >= 400) {
                    $exDetail = $request->attributes->get('exception_detail');
                    $content = $response->getContent();
                    $sqlSummary = ! empty($sqlTrace) ? ' | SQL_DONE: '.implode(' ; ', array_slice($sqlTrace, -8)) : '';
                    $errorMsg = $exDetail
                        ? mb_substr((string) $exDetail.$sqlSummary, 0, 2000)
                        : (is_string($content) ? mb_substr($content.$sqlSummary, 0, 2000) : null);
                } else {
                    $summary = 'HTTP '.$statusCode;
                }

                ApiCallLog::create([
                    'request_id' => $requestId,
                    'endpoint' => '/'.$request->path(),
                    'method' => $request->method(),
                    'user_id' => $user?->id,
                    'company_id' => is_numeric($companyId) ? (int) $companyId : null,
                    'ip_address' => $request->ip(),
                    'user_agent' => mb_substr((string) $request->userAgent(), 0, 500),
                    'app_version' => $request->header('X-App-Version'),
                    'request_headers' => $headers,
                    'request_payload' => $payload,
                    'status_code' => $statusCode,
                    'latency_ms' => $latencyMs,
                    'error_message' => $errorMsg,
                    'response_summary' => $summary,
                ]);
            } catch (\Throwable $e) {
                // Never break API responses if log write fails
            }
        }

        $response->headers->set('X-Request-Id', $requestId);

        return $response;
    }

    private function maskSensitive(array $data): array
    {
        $out = [];
        foreach ($data as $key => $value) {
            if (in_array(strtolower((string) $key), self::MASKED_KEYS, true)) {
                $out[$key] = '***MASKED***';
            } elseif (is_array($value)) {
                $out[$key] = $this->maskSensitive($value);
            } else {
                $out[$key] = is_string($value) ? mb_substr($value, 0, 500) : $value;
            }
        }

        return $out;
    }
}
