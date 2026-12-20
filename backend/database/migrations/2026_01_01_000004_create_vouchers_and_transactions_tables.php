<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public $withinTransaction = false;

    public function up(): void
    {
        Schema::create('vouchers', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->string('type', 30); // Sales, Purchase, Payment, Receipt, Sale Return, Purchase Return
            $table->string('voucher_number', 40)->nullable();
            $table->timestamp('voucher_date')->index();
            $table->double('amount_currency1')->default(0);
            $table->double('amount_currency2')->default(0);
            $table->double('amount_currency3')->default(0);
            $table->double('taxable_amount')->default(0);
            $table->double('cgst_amount')->default(0);
            $table->double('sgst_amount')->default(0);
            $table->double('igst_amount')->default(0);
            $table->text('narration')->nullable();
            $table->unsignedBigInteger('party_ledger_id')->nullable()->index();
            $table->unsignedBigInteger('voucher_ledger_id')->nullable()->index();
            $table->boolean('is_freeze')->default(false);
            $table->timestamp('freeze_date')->nullable();
            $table->string('freeze_in', 50)->nullable();
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
            $table->index(['company_id', 'type', 'is_deleted']);
        });

        Schema::create('voucher_entries', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->foreignId('voucher_id')->constrained('vouchers')->cascadeOnDelete();
            $table->foreignId('ledger_id')->constrained('ledgers')->cascadeOnDelete();
            $table->double('amount_currency1')->default(0);
            $table->double('amount_currency2')->default(0);
            $table->double('amount_currency3')->default(0);
            $table->string('entry_type', 40)->default('Amount'); // Amount | Sale Item | Purchase Item | etc.
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
        });

        Schema::create('voucher_items', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->foreignId('voucher_id')->constrained('vouchers')->cascadeOnDelete();
            $table->unsignedBigInteger('item_id')->nullable()->index();
            $table->string('item_name');
            $table->double('quantity')->default(0);
            $table->double('less_quantity')->default(0);
            $table->double('rate1')->default(0);
            $table->double('rate2')->default(0);
            $table->double('rate3')->default(0);
            $table->double('extra_charge_quantity')->default(0);
            $table->double('extra_charge_rate1')->default(0);
            $table->double('extra_charge_rate2')->default(0);
            $table->double('extra_charge_rate3')->default(0);
            $table->double('total1')->default(0);
            $table->double('total2')->default(0);
            $table->double('total3')->default(0);
            $table->string('unit_display_name', 30)->nullable();
            $table->double('taxable_amount')->default(0);
            $table->double('tax_rate')->default(0);
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
        });

        Schema::create('bhav_entries', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->unsignedBigInteger('voucher_id')->nullable()->index();
            $table->unsignedBigInteger('party_account_id')->nullable()->index();
            $table->double('debit_amount1')->default(0);
            $table->double('debit_amount2')->default(0);
            $table->double('debit_amount3')->default(0);
            $table->double('credit_amount1')->default(0);
            $table->double('credit_amount2')->default(0);
            $table->double('credit_amount3')->default(0);
            $table->string('bhav_type', 40)->default('Sales');
            $table->timestamp('bhav_date')->nullable();
            $table->text('narration')->nullable();
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
        });

        Schema::create('notes', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->unsignedBigInteger('voucher_id')->nullable()->index();
            $table->string('note_type', 30)->default('Voucher');
            $table->text('content');
            $table->foreignId('modified_by')->nullable()->constrained('users')->nullOnDelete();
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
        });

        Schema::create('attachments', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->unsignedBigInteger('voucher_id')->nullable()->index();
            $table->string('file_name');
            $table->string('mime_type', 100)->nullable();
            $table->unsignedBigInteger('size_bytes')->default(0);
            $table->string('drive_file_id')->nullable();
            $table->text('drive_web_view_link')->nullable();
            $table->string('local_path')->nullable();
            $table->foreignId('uploaded_by')->nullable()->constrained('users')->nullOnDelete();
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('attachments');
        Schema::dropIfExists('notes');
        Schema::dropIfExists('bhav_entries');
        Schema::dropIfExists('voucher_items');
        Schema::dropIfExists('voucher_entries');
        Schema::dropIfExists('vouchers');
    }
};
