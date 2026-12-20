<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Company extends Model
{
    protected $fillable = [
        'user_id', 'name', 'code', 'address', 'locality', 'city', 'state',
        'contact_no', 'gstin_no', 'logo_drive_file_id', 'logo_url',
        'currency_code', 'currency_name', 'currency_symbol', 'decimal_precision',
        'currency2_code', 'currency2_symbol', 'currency3_code', 'currency3_symbol',
        'currency_count', 'mode', 'date_format', 'version', 'is_online', 'is_deleted',
    ];

    protected function casts(): array
    {
        return [
            'is_online' => 'boolean',
            'is_deleted' => 'boolean',
            'decimal_precision' => 'integer',
            'currency_count' => 'integer',
        ];
    }

    public function owner()
    {
        return $this->belongsTo(User::class, 'user_id');
    }

    public function configurations()
    {
        return $this->hasMany(Configuration::class);
    }

    public function ledgers()
    {
        return $this->hasMany(Ledger::class);
    }

    public function items()
    {
        return $this->hasMany(Item::class);
    }

    public function vouchers()
    {
        return $this->hasMany(Voucher::class);
    }
}
