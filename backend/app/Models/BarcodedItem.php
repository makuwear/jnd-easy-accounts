<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class BarcodedItem extends Model
{
    protected $fillable = [
        'company_id', 'box_number', 'category_name', 'product_name', 'product_code',
        'ring_size', 'gross_wt', 'stone_wt', 'stone_pcs', 'net_wt', 'sr_no',
        'purchase_date', 'purchase_voucher_id', 'is_sale', 'sale_date', 'sale_voucher_id',
        'is_deleted',
    ];

    protected function casts(): array
    {
        return [
            'purchase_date' => 'datetime',
            'sale_date' => 'datetime',
            'is_sale' => 'boolean',
            'is_deleted' => 'boolean',
            'gross_wt' => 'float',
            'stone_wt' => 'float',
            'net_wt' => 'float',
        ];
    }
}
