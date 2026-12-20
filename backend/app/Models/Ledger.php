<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Ledger extends Model
{
    protected $fillable = [
        'company_id', 'name', 'locality', 'address', 'city', 'state', 'gstin_no',
        'primary_mobile_no', 'credit_period', 'credit_limit_level1', 'credit_limit_level2',
        'under_id', 'is_group', 'is_ledger', 'is_system', 'account_type',
        'opening_balance_currency1', 'opening_balance_currency2', 'opening_balance_currency3',
        'current_balance_currency1', 'current_balance_currency2', 'current_balance_currency3',
        'is_deleted',
    ];

    protected function casts(): array
    {
        return [
            'is_group' => 'boolean',
            'is_ledger' => 'boolean',
            'is_system' => 'boolean',
            'is_deleted' => 'boolean',
            'credit_limit_level1' => 'float',
            'credit_limit_level2' => 'float',
            'opening_balance_currency1' => 'float',
            'opening_balance_currency2' => 'float',
            'opening_balance_currency3' => 'float',
            'current_balance_currency1' => 'float',
            'current_balance_currency2' => 'float',
            'current_balance_currency3' => 'float',
        ];
    }

    public function parentGroup()
    {
        return $this->belongsTo(self::class, 'under_id');
    }
}
