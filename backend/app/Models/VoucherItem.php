<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class VoucherItem extends Model
{
    protected $fillable = [
        'company_id', 'voucher_id', 'item_id', 'item_name',
        'quantity', 'less_quantity', 'rate1', 'rate2', 'rate3',
        'extra_charge_quantity', 'extra_charge_rate1', 'extra_charge_rate2', 'extra_charge_rate3',
        'total1', 'total2', 'total3', 'unit_display_name', 'taxable_amount', 'tax_rate', 'is_deleted',
    ];

    protected function casts(): array
    {
        return ['is_deleted' => 'boolean'];
    }
}
