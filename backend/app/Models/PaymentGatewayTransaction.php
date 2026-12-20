<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class PaymentGatewayTransaction extends Model
{
    protected $fillable = [
        'user_id', 'company_id', 'gateway', 'gateway_order_id', 'gateway_payment_id',
        'gateway_refund_id', 'gateway_signature', 'amount', 'currency', 'status',
        'method', 'failure_reason', 'reconciliation_status', 'webhook_payload',
    ];

    protected function casts(): array
    {
        return ['webhook_payload' => 'array'];
    }

    public function user()
    {
        return $this->belongsTo(User::class);
    }

    public function company()
    {
        return $this->belongsTo(Company::class);
    }
}
