<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('checkout_groups', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('user_id')->constrained('users')->restrictOnDelete();
            $table->string('code', 30)->unique();
            $table->string('payment_method', 20);
            $table->string('status', 20)->default('pending')->index();
            $table->unsignedBigInteger('subtotal');
            $table->unsignedBigInteger('shipping_fee');
            $table->unsignedBigInteger('discount_amount')->default(0);
            $table->unsignedBigInteger('total_amount');
            $table->string('voucher_code', 60)->nullable();
            $table->timestamps();
            $table->index(['user_id', 'created_at']);
        });

        Schema::table('orders', function (Blueprint $table): void {
            $table->foreignUlid('checkout_group_id')->nullable()->after('shop_id')->constrained('checkout_groups')->nullOnDelete();
            $table->index(['checkout_group_id', 'created_at']);
        });
        Schema::table('addresses', function (Blueprint $table): void { $table->json('provider_mappings')->nullable(); });
        Schema::table('shops', function (Blueprint $table): void { $table->json('shipping_provider_mappings')->nullable(); });

        Schema::table('payments', function (Blueprint $table): void {
            $table->foreignUlid('checkout_group_id')->nullable()->after('order_id')->constrained('checkout_groups')->nullOnDelete();
            $table->foreignUlid('user_id')->nullable()->after('checkout_group_id')->constrained('users')->nullOnDelete();
            $table->char('currency', 3)->default('VND')->after('amount');
            $table->string('transaction_ref', 80)->nullable()->unique()->after('provider_request_id');
            $table->json('request_payload')->nullable()->after('payment_url');
            $table->json('response_payload')->nullable()->after('raw_response');
            $table->unsignedBigInteger('refund_amount')->default(0);
            $table->string('refund_status', 30)->nullable()->index();
            $table->text('refund_reason')->nullable();
            $table->string('provider_refund_ref', 200)->nullable()->unique();
            $table->index(['checkout_group_id', 'status']);
        });
        DB::table('payments')->whereNull('user_id')->get(['id', 'order_id'])->each(function ($payment): void {
            $userId = DB::table('orders')->where('id', $payment->order_id)->value('user_id');
            if ($userId) DB::table('payments')->where('id', $payment->id)->update(['user_id' => $userId]);
        });

        Schema::create('vouchers', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('code', 60)->unique();
            $table->string('type', 20); // platform|shop
            $table->string('discount_type', 20); // fixed|percentage
            $table->unsignedBigInteger('discount_value');
            $table->unsignedBigInteger('min_order_value')->default(0);
            $table->unsignedBigInteger('max_discount')->nullable();
            $table->unsignedInteger('usage_limit')->nullable();
            $table->unsignedInteger('usage_per_user')->default(1);
            $table->unsignedInteger('used_count')->default(0);
            $table->timestamp('starts_at')->nullable();
            $table->timestamp('expires_at')->nullable();
            $table->string('status', 20)->default('active')->index();
            $table->foreignUlid('shop_id')->nullable()->constrained('shops')->cascadeOnDelete();
            $table->foreignUlid('created_by')->constrained('users')->restrictOnDelete();
            $table->timestamps();
            $table->index(['shop_id', 'status', 'expires_at']);
        });

        Schema::create('voucher_usages', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('voucher_id')->constrained('vouchers')->cascadeOnDelete();
            $table->foreignUlid('user_id')->constrained('users')->restrictOnDelete();
            $table->foreignUlid('checkout_group_id')->nullable()->constrained('checkout_groups')->cascadeOnDelete();
            $table->foreignUlid('order_id')->nullable()->constrained('orders')->cascadeOnDelete();
            $table->string('status', 20)->default('reserved')->index();
            $table->unsignedBigInteger('discount_amount');
            $table->timestamp('reserved_at')->nullable();
            $table->timestamp('consumed_at')->nullable();
            $table->timestamp('released_at')->nullable();
            $table->timestamps();
            $table->index(['voucher_id', 'status']);
            $table->index(['user_id', 'voucher_id', 'status']);
        });

        Schema::create('shipments', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('order_id')->unique()->constrained('orders')->cascadeOnDelete();
            $table->string('provider', 30);
            $table->string('service_code', 60);
            $table->string('tracking_code', 120)->nullable()->unique();
            $table->unsignedBigInteger('shipping_fee');
            $table->string('status', 30)->default('pending')->index();
            $table->json('provider_payload')->nullable();
            $table->timestamp('estimated_delivery')->nullable();
            $table->timestamp('shipped_at')->nullable();
            $table->timestamp('delivered_at')->nullable();
            $table->timestamps();
            $table->index(['provider', 'status', 'updated_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('shipments');
        Schema::dropIfExists('voucher_usages');
        Schema::dropIfExists('vouchers');
        Schema::table('addresses', function (Blueprint $table): void { $table->dropColumn('provider_mappings'); });
        Schema::table('shops', function (Blueprint $table): void { $table->dropColumn('shipping_provider_mappings'); });
        Schema::table('payments', function (Blueprint $table): void {
            $table->dropForeign(['checkout_group_id']); $table->dropForeign(['user_id']);
            $table->dropColumn(['checkout_group_id', 'user_id', 'currency', 'transaction_ref', 'request_payload', 'response_payload', 'refund_amount', 'refund_status', 'refund_reason', 'provider_refund_ref']);
        });
        Schema::table('orders', function (Blueprint $table): void { $table->dropForeign(['checkout_group_id']); $table->dropColumn('checkout_group_id'); });
        Schema::dropIfExists('checkout_groups');
    }
};
