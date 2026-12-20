<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class LedgerPriceList extends Model
{
    protected $fillable = [
        'company_id', 'ledger_id', 'item_id', 'name',
        'price_currency1', 'price_currency2', 'price_currency3',
        'extra_charge_rate1', 'extra_charge_rate2', 'extra_charge_rate3',
        'unit', 'unit_display_name', 'remark', 'is_deleted',
    ];

    protected function casts(): array
    {
        return [
            'is_deleted' => 'boolean',
            'price_currency1' => 'float',
            'price_currency2' => 'float',
            'price_currency3' => 'float',
            'extra_charge_rate1' => 'float',
            'extra_charge_rate2' => 'float',
            'extra_charge_rate3' => 'float',
        ];
    }
}
