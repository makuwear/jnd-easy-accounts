<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Note extends Model
{
    protected $fillable = ['company_id', 'voucher_id', 'note_type', 'content', 'modified_by', 'is_deleted'];

    protected function casts(): array
    {
        return ['is_deleted' => 'boolean'];
    }
}
