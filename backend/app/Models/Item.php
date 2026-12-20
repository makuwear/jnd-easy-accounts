<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Item extends Model
{
    protected $fillable = [
        'company_id', 'name', 'under_id', 'is_group',
        'price_currency1', 'price_currency2', 'price_currency3',
        'extra_charge_rate1', 'extra_charge_rate2', 'extra_charge_rate3',
        'unit_id', 'unit_display_name', 'hsn_sac_code', 'tax_rate', 'remark',
        'gross_opening_stock', 'nett_opening_stock', 'gross_quantity', 'nett_quantity',
        'is_deleted',
    ];

    protected function casts(): array
    {
        return [
            'is_group' => 'boolean',
            'is_deleted' => 'boolean',
            'price_currency1' => 'float',
            'price_currency2' => 'float',
            'price_currency3' => 'float',
            'extra_charge_rate1' => 'float',
            'extra_charge_rate2' => 'float',
            'extra_charge_rate3' => 'float',
            'tax_rate' => 'float',
            'gross_opening_stock' => 'float',
            'nett_opening_stock' => 'float',
            'gross_quantity' => 'float',
            'nett_quantity' => 'float',
        ];
    }
}
