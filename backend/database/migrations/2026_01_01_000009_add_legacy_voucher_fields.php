<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public $withinTransaction = false;

    public function up(): void
    {
        Schema::table('vouchers', function (Blueprint $table) {
            if (! Schema::hasColumn('vouchers', 'tax_mode')) {
                $table->string('tax_mode', 40)->nullable();
            }
            if (! Schema::hasColumn('vouchers', 'discount_percent')) {
                $table->double('discount_percent')->default(0);
            }
            if (! Schema::hasColumn('vouchers', 'discount_amount')) {
                $table->double('discount_amount')->default(0);
            }
            if (! Schema::hasColumn('vouchers', 'tax_type')) {
                $table->string('tax_type', 30)->nullable();
            }
            if (! Schema::hasColumn('vouchers', 'receipt_payment_type')) {
                $table->string('receipt_payment_type', 40)->nullable();
            }
            if (! Schema::hasColumn('vouchers', 'receipt_payment_amount')) {
                $table->double('receipt_payment_amount')->default(0);
            }
        });

        Schema::table('voucher_items', function (Blueprint $table) {
            if (! Schema::hasColumn('voucher_items', 'is_return')) {
                $table->boolean('is_return')->default(false);
            }
        });
    }

    public function down(): void
    {
        Schema::table('voucher_items', function (Blueprint $table) {
            if (Schema::hasColumn('voucher_items', 'is_return')) {
                $table->dropColumn('is_return');
            }
        });
        Schema::table('vouchers', function (Blueprint $table) {
            foreach (['tax_mode', 'discount_percent', 'discount_amount', 'tax_type', 'receipt_payment_type', 'receipt_payment_amount'] as $col) {
                if (Schema::hasColumn('vouchers', $col)) {
                    $table->dropColumn($col);
                }
            }
        });
    }
};
