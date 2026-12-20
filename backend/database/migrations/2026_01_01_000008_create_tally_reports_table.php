<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public $withinTransaction = false;

    public function up(): void
    {
        Schema::create('tally_reports', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->foreignId('user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->foreignId('ledger_id')->constrained('ledgers')->cascadeOnDelete();
            $table->string('ledger_name', 160)->nullable();
            $table->date('from_date')->nullable();
            $table->date('to_date')->nullable();
            $table->string('source_file_name')->nullable();
            $table->string('source_mime', 100)->nullable();
            $table->string('drive_file_id')->nullable();
            $table->text('extracted_text')->nullable();
            $table->longText('client_entries_json')->nullable();
            $table->longText('our_entries_json')->nullable();
            $table->longText('result_json')->nullable();
            $table->string('status', 30)->default('completed');
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
            $table->index(['company_id', 'ledger_id', 'is_deleted']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('tally_reports');
    }
};
