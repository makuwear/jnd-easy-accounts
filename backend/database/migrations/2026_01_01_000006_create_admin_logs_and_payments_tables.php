<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public $withinTransaction = false;

    public function up(): void
    {
        Schema::create('subscriptions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
            $table->string('plan_name')->default('Pro Unlimited');
            $table->string('status', 30)->default('active');
            $table->double('amount')->default(0);
            $table->string('currency', 10)->default('INR');
            $table->timestamp('starts_at')->nullable();
            $table->timestamp('ends_at')->nullable();
            $table->timestamps();
        });

        Schema::create('payment_gateway_transactions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->foreignId('company_id')->nullable()->constrained('companies')->nullOnDelete();
            $table->string('gateway', 40)->default('razorpay');
            $table->string('gateway_order_id')->nullable()->index();
            $table->string('gateway_payment_id')->nullable()->index();
            $table->string('gateway_refund_id')->nullable();
            $table->string('gateway_signature')->nullable();
            $table->double('amount')->default(0);
            $table->string('currency', 10)->default('INR');
            $table->string('status', 40)->default('created'); // created|authorized|captured|failed|refunded
            $table->string('method', 40)->nullable();
            $table->string('failure_reason')->nullable();
            $table->string('reconciliation_status', 30)->default('pending');
            $table->json('webhook_payload')->nullable();
            $table->timestamps();
        });

        Schema::create('api_call_logs', function (Blueprint $table) {
            $table->id();
            $table->uuid('request_id')->index();
            $table->string('endpoint');
            $table->string('method', 12);
            $table->unsignedBigInteger('user_id')->nullable()->index();
            $table->unsignedBigInteger('company_id')->nullable()->index();
            $table->string('ip_address', 45)->nullable();
            $table->text('user_agent')->nullable();
            $table->string('app_version', 30)->nullable();
            $table->json('request_headers')->nullable();
            $table->json('request_payload')->nullable();
            $table->unsignedSmallInteger('status_code')->index();
            $table->unsignedInteger('latency_ms')->default(0);
            $table->text('error_message')->nullable();
            $table->text('response_summary')->nullable();
            $table->timestamps();
            $table->index('created_at');
        });

        Schema::create('audit_logs', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('user_id')->nullable()->index();
            $table->unsignedBigInteger('company_id')->nullable()->index();
            $table->string('action', 60);
            $table->string('entity_type', 60);
            $table->unsignedBigInteger('entity_id')->nullable();
            $table->json('metadata')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('audit_logs');
        Schema::dropIfExists('api_call_logs');
        Schema::dropIfExists('payment_gateway_transactions');
        Schema::dropIfExists('subscriptions');
    }
};
