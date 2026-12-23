<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class VoucherItem extends Model
{
    protected $fillable = [
        'company_id', 'voucher_id', 'item_id', 'item_name',
        'quantity', 'less_quantity', 'rate1', 'rate2', 'rate3',
        'extra_charge_quantity', 'extra_charge_rate1', 'extra_charge_rate2', 'extra_charge_rate3',
        'total1', 'total2', 'total3', 'unit_display_name', 'taxable_amount', 'tax_rate',
        'is_return', 'is_deleted',
    ];

    protected function casts(): array
    {
        return [
            'is_return' => 'boolean',
            'is_deleted' => 'boolean',
            'quantity' => 'float',
            'less_quantity' => 'float',
            'rate1' => 'float',
            'rate2' => 'float',
            'rate3' => 'float',
            'extra_charge_quantity' => 'float',
            'extra_charge_rate1' => 'float',
            'extra_charge_rate2' => 'float',
            'extra_charge_rate3' => 'float',
            'total1' => 'float',
            'total2' => 'float',
            'total3' => 'float',
            'taxable_amount' => 'float',
            'tax_rate' => 'float',
        ];
    }
}
