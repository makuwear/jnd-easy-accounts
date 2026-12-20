<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class VoucherBox extends Model
{
    protected $fillable = ['company_id', 'box_id', 'voucher_id', 'gross_wt', 'is_deleted'];

    protected function casts(): array
    {
        return ['is_deleted' => 'boolean', 'gross_wt' => 'float'];
    }

    public function box()
    {
        return $this->belongsTo(Box::class);
    }
}
