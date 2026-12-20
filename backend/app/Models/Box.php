<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Box extends Model
{
    protected $fillable = ['company_id', 'box_name', 'gross_wt', 'details', 'is_deleted'];

    protected function casts(): array
    {
        return ['is_deleted' => 'boolean', 'gross_wt' => 'float'];
    }
}
