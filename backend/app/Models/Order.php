<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Order extends Model
{
    protected $fillable = [
        'company_id', 'order_type', 'order_date', 'due_date',
        'party_ledger_id', 'note', 'status', 'is_deleted',
    ];

    protected function casts(): array
    {
        return [
            'order_date' => 'datetime',
            'due_date' => 'datetime',
            'is_deleted' => 'boolean',
        ];
    }

    public function party()
    {
        return $this->belongsTo(Ledger::class, 'party_ledger_id');
    }

    public function items()
    {
        return $this->hasMany(OrderItem::class)->where('is_deleted', false);
    }
}
