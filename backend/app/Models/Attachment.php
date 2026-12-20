<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Attachment extends Model
{
    protected $fillable = [
        'company_id', 'voucher_id', 'file_name', 'mime_type',
        'size_bytes', 'drive_file_id', 'drive_web_view_link', 'local_path',
        'uploaded_by', 'is_deleted',
    ];

    protected function casts(): array
    {
        return ['is_deleted' => 'boolean'];
    }
}
