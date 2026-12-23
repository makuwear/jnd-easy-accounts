<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Voucher extends Model
{
    protected $fillable = [
        'company_id', 'type', 'voucher_number', 'voucher_date',
        'amount_currency1', 'amount_currency2', 'amount_currency3',
        'taxable_amount', 'cgst_amount', 'sgst_amount', 'igst_amount',
        'tax_mode', 'tax_type', 'discount_percent', 'discount_amount',
        'receipt_payment_type', 'receipt_payment_amount',
        'narration', 'party_ledger_id', 'voucher_ledger_id',
        'is_freeze', 'freeze_date', 'freeze_in', 'is_deleted',
    ];

    protected function casts(): array
    {
        return [
            'voucher_date' => 'datetime',
            'freeze_date' => 'datetime',
            'is_freeze' => 'boolean',
            'is_deleted' => 'boolean',
            'amount_currency1' => 'float',
            'amount_currency2' => 'float',
            'amount_currency3' => 'float',
            'taxable_amount' => 'float',
            'cgst_amount' => 'float',
            'sgst_amount' => 'float',
            'igst_amount' => 'float',
            'discount_percent' => 'float',
            'discount_amount' => 'float',
            'receipt_payment_amount' => 'float',
        ];
    }

    public function partyLedger()
    {
        return $this->belongsTo(Ledger::class, 'party_ledger_id');
    }

    public function voucherLedger()
    {
        return $this->belongsTo(Ledger::class, 'voucher_ledger_id');
    }

    public function entries()
    {
        return $this->hasMany(VoucherEntry::class)->where('is_deleted', false);
    }

    public function items()
    {
        return $this->hasMany(VoucherItem::class)->where('is_deleted', false);
    }

    public function bhavEntries()
    {
        return $this->hasMany(BhavEntry::class)->where('is_deleted', false);
    }

    public function notes()
    {
        return $this->hasMany(Note::class)->where('is_deleted', false);
    }

    public function attachments()
    {
        return $this->hasMany(Attachment::class)->where('is_deleted', false);
    }

    public function boxes()
    {
        return $this->hasMany(VoucherBox::class)->where('is_deleted', false);
    }
}
