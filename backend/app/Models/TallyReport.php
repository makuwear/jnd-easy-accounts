<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class TallyReport extends Model
{
    protected $fillable = [
        'company_id',
        'user_id',
        'ledger_id',
        'ledger_name',
        'from_date',
        'to_date',
        'source_file_name',
        'source_mime',
        'drive_file_id',
        'extracted_text',
        'client_entries_json',
        'our_entries_json',
        'result_json',
        'status',
        'is_deleted',
    ];

    protected function casts(): array
    {
        return [
            'is_deleted' => 'boolean',
            'from_date' => 'date',
            'to_date' => 'date',
        ];
    }

    public function ledger()
    {
        return $this->belongsTo(Ledger::class);
    }
}
