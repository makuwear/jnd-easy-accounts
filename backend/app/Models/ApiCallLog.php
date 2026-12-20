<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class ApiCallLog extends Model
{
    protected $fillable = [
        'request_id', 'endpoint', 'method', 'user_id', 'company_id',
        'ip_address', 'user_agent', 'app_version', 'request_headers',
        'request_payload', 'status_code', 'latency_ms', 'error_message', 'response_summary',
    ];

    protected function casts(): array
    {
        return [
            'request_headers' => 'array',
            'request_payload' => 'array',
        ];
    }

    public function user()
    {
        return $this->belongsTo(User::class);
    }
}
