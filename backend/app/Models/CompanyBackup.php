<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class CompanyBackup extends Model
{
    protected $fillable = [
        'company_id',
        'user_id',
        'storage_type',
        'drive_file_id',
        'drive_web_view_link',
        'snapshot_json',
        'size_bytes',
    ];
}
