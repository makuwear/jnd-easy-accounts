<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public $withinTransaction = false;

    public function up(): void
    {
        Schema::create('boxes', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->string('box_name');
            $table->double('gross_wt')->default(0);
            $table->text('details')->nullable();
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
        });

        Schema::create('voucher_boxes', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->foreignId('box_id')->constrained('boxes')->cascadeOnDelete();
            $table->foreignId('voucher_id')->constrained('vouchers')->cascadeOnDelete();
            $table->double('gross_wt')->default(0);
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
        });

        Schema::create('barcoded_items', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->string('box_number', 60)->nullable();
            $table->string('category_name')->nullable();
            $table->string('product_name');
            $table->string('product_code')->index();
            $table->integer('ring_size')->default(0);
            $table->double('gross_wt')->default(0);
            $table->double('stone_wt')->default(0);
            $table->integer('stone_pcs')->default(0);
            $table->double('net_wt')->default(0);
            $table->integer('sr_no')->default(0);
            $table->timestamp('purchase_date')->nullable();
            $table->unsignedBigInteger('purchase_voucher_id')->nullable();
            $table->boolean('is_sale')->default(false);
            $table->timestamp('sale_date')->nullable();
            $table->unsignedBigInteger('sale_voucher_id')->nullable();
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
        });

        Schema::create('barcoded_item_voucher_links', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->foreignId('voucher_id')->constrained('vouchers')->cascadeOnDelete();
            $table->foreignId('barcoded_item_id')->constrained('barcoded_items')->cascadeOnDelete();
            $table->unsignedBigInteger('voucher_item_id')->nullable();
            $table->string('type_of_item', 20)->default('1');
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
        });

        Schema::create('orders', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->string('order_type', 20)->default('order'); // order | vendor
            $table->timestamp('order_date');
            $table->timestamp('due_date')->nullable();
            $table->unsignedBigInteger('party_ledger_id')->nullable()->index();
            $table->text('note')->nullable();
            $table->string('status', 30)->default('Pending');
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
        });

        Schema::create('order_items', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->foreignId('order_id')->constrained('orders')->cascadeOnDelete();
            $table->unsignedBigInteger('item_id')->nullable();
            $table->unsignedBigInteger('barcoded_item_id')->nullable();
            $table->string('item_name');
            $table->double('quantity')->default(1);
            $table->string('unit', 30)->nullable();
            $table->string('unit_display_name', 30)->nullable();
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
        });

        Schema::create('todos', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->unsignedBigInteger('ledger_id')->nullable()->index();
            $table->timestamp('todo_date');
            $table->text('details');
            $table->boolean('is_completed')->default(false);
            $table->string('recurring_type', 30)->nullable();
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('todos');
        Schema::dropIfExists('order_items');
        Schema::dropIfExists('orders');
        Schema::dropIfExists('barcoded_item_voucher_links');
        Schema::dropIfExists('barcoded_items');
        Schema::dropIfExists('voucher_boxes');
        Schema::dropIfExists('boxes');
    }
};
