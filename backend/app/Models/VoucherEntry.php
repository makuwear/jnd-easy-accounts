<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class VoucherEntry extends Model
{
    protected $fillable = [
        'company_id', 'voucher_id', 'ledger_id',
        'amount_currency1', 'amount_currency2', 'amount_currency3',
        'entry_type', 'is_deleted',
    ];

    protected function casts(): array
    {
        return [
            'is_deleted' => 'boolean',
            'amount_currency1' => 'float',
            'amount_currency2' => 'float',
            'amount_currency3' => 'float',
        ];
    }

    public function ledger()
    {
        return $this->belongsTo(Ledger::class);
    }
}
