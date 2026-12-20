<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class BarcodedItemVoucherLink extends Model
{
    protected $fillable = [
        'company_id', 'voucher_id', 'barcoded_item_id', 'voucher_item_id', 'type_of_item', 'is_deleted',
    ];

    protected function casts(): array
    {
        return ['is_deleted' => 'boolean'];
    }
}
