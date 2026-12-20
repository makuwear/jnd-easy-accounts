<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Unit extends Model
{
    protected $fillable = ['company_id', 'name', 'short_name', 'unit_precision', 'is_deleted'];

    protected function casts(): array
    {
        return ['is_deleted' => 'boolean', 'unit_precision' => 'integer'];
    }
}
