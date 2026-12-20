<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class BhavEntry extends Model
{
    protected $fillable = [
        'company_id', 'voucher_id', 'party_account_id',
        'debit_amount1', 'debit_amount2', 'debit_amount3',
        'credit_amount1', 'credit_amount2', 'credit_amount3',
        'bhav_type', 'bhav_date', 'narration', 'is_deleted',
    ];

    protected function casts(): array
    {
        return ['bhav_date' => 'datetime', 'is_deleted' => 'boolean'];
    }

    public function party()
    {
        return $this->belongsTo(Ledger::class, 'party_account_id');
    }
}
