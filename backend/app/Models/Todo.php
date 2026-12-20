<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Todo extends Model
{
    protected $fillable = [
        'company_id', 'ledger_id', 'todo_date', 'details',
        'is_completed', 'recurring_type', 'is_deleted',
    ];

    protected function casts(): array
    {
        return [
            'todo_date' => 'datetime',
            'is_completed' => 'boolean',
            'is_deleted' => 'boolean',
        ];
    }

    public function ledger()
    {
        return $this->belongsTo(Ledger::class);
    }
}
