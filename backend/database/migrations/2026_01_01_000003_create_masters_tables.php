<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public $withinTransaction = false;

    public function up(): void
    {
        Schema::create('ledgers', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->string('name');
            $table->string('locality')->nullable();
            $table->string('address')->nullable();
            $table->string('city')->nullable();
            $table->string('state')->nullable();
            $table->string('gstin_no', 30)->nullable();
            $table->string('primary_mobile_no', 30)->nullable();
            $table->string('credit_period', 30)->nullable();
            $table->double('credit_limit_level1')->default(0);
            $table->double('credit_limit_level2')->default(0);
            $table->unsignedBigInteger('under_id')->nullable()->index();
            $table->boolean('is_group')->default(false);
            $table->boolean('is_ledger')->default(true);
            $table->boolean('is_system')->default(false);
            $table->string('account_type', 20)->nullable(); // Credit | Debit
            $table->double('opening_balance_currency1')->default(0);
            $table->double('opening_balance_currency2')->default(0);
            $table->double('opening_balance_currency3')->default(0);
            $table->double('current_balance_currency1')->default(0);
            $table->double('current_balance_currency2')->default(0);
            $table->double('current_balance_currency3')->default(0);
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
            $table->index(['company_id', 'is_group', 'is_deleted']);
        });

        Schema::create('units', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->string('name');
            $table->string('short_name', 30);
            $table->unsignedSmallInteger('unit_precision')->default(3);
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
        });

        Schema::create('items', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->string('name');
            $table->unsignedBigInteger('under_id')->nullable()->index();
            $table->boolean('is_group')->default(false);
            $table->double('price_currency1')->default(0);
            $table->double('price_currency2')->default(0);
            $table->double('price_currency3')->default(0);
            $table->double('extra_charge_rate1')->default(0);
            $table->double('extra_charge_rate2')->default(0);
            $table->double('extra_charge_rate3')->default(0);
            $table->unsignedBigInteger('unit_id')->nullable();
            $table->string('unit_display_name', 30)->nullable();
            $table->string('hsn_sac_code', 30)->nullable();
            $table->double('tax_rate')->default(0);
            $table->text('remark')->nullable();
            $table->double('gross_opening_stock')->default(0);
            $table->double('nett_opening_stock')->default(0);
            $table->double('gross_quantity')->default(0);
            $table->double('nett_quantity')->default(0);
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
            $table->index(['company_id', 'is_group', 'is_deleted']);
        });

        Schema::create('ledger_price_lists', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->foreignId('ledger_id')->constrained('ledgers')->cascadeOnDelete();
            $table->foreignId('item_id')->constrained('items')->cascadeOnDelete();
            $table->string('name')->nullable();
            $table->double('price_currency1')->default(0);
            $table->double('price_currency2')->default(0);
            $table->double('price_currency3')->default(0);
            $table->double('extra_charge_rate1')->default(0);
            $table->double('extra_charge_rate2')->default(0);
            $table->double('extra_charge_rate3')->default(0);
            $table->string('unit', 30)->nullable();
            $table->string('unit_display_name', 30)->nullable();
            $table->text('remark')->nullable();
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
            $table->unique(['company_id', 'ledger_id', 'item_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('ledger_price_lists');
        Schema::dropIfExists('items');
        Schema::dropIfExists('units');
        Schema::dropIfExists('ledgers');
    }
};
