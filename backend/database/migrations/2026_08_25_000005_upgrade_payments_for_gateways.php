<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('payments', function (Blueprint $table): void {
            $table->index('order_id', 'payments_order_id_index');
            $table->dropUnique(['order_id']);
            $table->renameColumn('transaction_id', 'provider_transaction_id');
        });

        Schema::table('payments', function (Blueprint $table): void {
            $table->string('provider_request_id', 200)->nullable()->unique()->after('provider_transaction_id');
            $table->text('payment_url')->nullable()->after('status');
            $table->json('raw_response')->nullable()->after('payment_url');
            $table->timestamp('failed_at')->nullable()->after('paid_at');
            $table->timestamp('expires_at')->nullable()->after('failed_at')->index();
            $table->index(['order_id', 'created_at']);
        });
    }

    public function down(): void
    {
        Schema::table('payments', function (Blueprint $table): void {
            $table->dropIndex(['order_id', 'created_at']);
            $table->dropIndex(['expires_at']);
            $table->dropUnique(['provider_request_id']);
            $table->dropColumn(['provider_request_id', 'payment_url', 'raw_response', 'failed_at', 'expires_at']);
            $table->renameColumn('provider_transaction_id', 'transaction_id');
            $table->unique('order_id');
            $table->dropIndex('payments_order_id_index');
        });
    }
};
