<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class OrderItem extends Model
{
    protected $fillable = [
        'company_id', 'order_id', 'item_id', 'barcoded_item_id',
        'item_name', 'quantity', 'unit', 'unit_display_name', 'is_deleted',
    ];

    protected function casts(): array
    {
        return ['is_deleted' => 'boolean', 'quantity' => 'float'];
    }
}
