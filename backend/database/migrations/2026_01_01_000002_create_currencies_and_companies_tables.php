<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public $withinTransaction = false;

    public function up(): void
    {
        Schema::create('currencies', function (Blueprint $table) {
            $table->id();
            $table->string('code', 10)->unique();
            $table->string('name');
            $table->string('symbol', 16);
            $table->string('country')->nullable();
            $table->unsignedSmallInteger('decimal_precision')->default(2);
            $table->boolean('is_active')->default(true);
            $table->timestamps();
        });

        Schema::create('companies', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
            $table->string('name');
            $table->string('code')->nullable();
            $table->string('address')->nullable();
            $table->string('locality')->nullable();
            $table->string('city')->nullable();
            $table->string('state')->nullable();
            $table->string('contact_no', 40)->nullable();
            $table->string('gstin_no', 30)->nullable();
            $table->string('logo_drive_file_id')->nullable();
            $table->string('logo_url')->nullable();
            $table->string('currency_code', 10)->default('INR');
            $table->string('currency_name')->default('Indian Rupee');
            $table->string('currency_symbol', 16)->default('₹');
            $table->unsignedSmallInteger('decimal_precision')->default(2);
            $table->string('currency2_code', 10)->nullable();
            $table->string('currency2_symbol', 16)->nullable();
            $table->string('currency3_code', 10)->nullable();
            $table->string('currency3_symbol', 16)->nullable();
            $table->unsignedSmallInteger('currency_count')->default(1);
            $table->string('mode', 30)->default('Simple');
            $table->string('date_format', 30)->default('yyyy-MM-dd');
            $table->string('version', 20)->default('6.5.7');
            $table->boolean('is_online')->default(true);
            $table->boolean('is_deleted')->default(false);
            $table->timestamps();
        });

        Schema::create('company_users', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->foreignId('user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->string('email')->nullable();
            $table->string('user_name')->nullable();
            $table->string('mobile_no', 30)->nullable();
            $table->string('access_type', 20)->default('Admin'); // Admin | Limited
            $table->boolean('is_active')->default(true);
            $table->timestamps();
        });

        Schema::create('user_accesses', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
            $table->string('access_type', 30); // ACCOUNT | STOCK
            $table->unsignedBigInteger('target_id');
            $table->timestamps();
        });

        Schema::create('configurations', function (Blueprint $table) {
            $table->id();
            $table->foreignId('company_id')->constrained('companies')->cascadeOnDelete();
            $table->string('name');
            $table->string('category')->default('Feature');
            $table->text('value')->nullable();
            $table->timestamps();
            $table->unique(['company_id', 'name']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('configurations');
        Schema::dropIfExists('user_accesses');
        Schema::dropIfExists('company_users');
        Schema::dropIfExists('companies');
        Schema::dropIfExists('currencies');
    }
};
