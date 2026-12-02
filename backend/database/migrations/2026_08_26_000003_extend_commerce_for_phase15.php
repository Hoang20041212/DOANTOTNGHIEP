<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('shops', function (Blueprint $table): void {
            $table->text('cover_url')->nullable()->after('logo_url');
            $table->string('phone', 20)->nullable()->after('description');
            $table->string('address', 255)->nullable()->after('phone');
        });

        Schema::table('orders', function (Blueprint $table): void {
            $table->foreignUlid('shop_id')->nullable()->after('user_id')->constrained('shops')->nullOnDelete();
            $table->text('cancel_reason')->nullable()->after('status');
            $table->timestamp('stock_restored_at')->nullable()->after('cancel_reason');
            $table->index(['shop_id', 'status', 'created_at']);
        });

        DB::table('orders')->orderBy('id')->each(function (object $order): void {
            $shopId = DB::table('order_items')->where('order_id', $order->id)->value('shop_id');
            if ($shopId) {
                DB::table('orders')->where('id', $order->id)->update(['shop_id' => $shopId]);
            }
        });
    }

    public function down(): void
    {
        Schema::table('orders', function (Blueprint $table): void {
            $table->dropIndex(['shop_id', 'status', 'created_at']);
            $table->dropConstrainedForeignId('shop_id');
            $table->dropColumn(['cancel_reason', 'stock_restored_at']);
        });
        Schema::table('shops', fn (Blueprint $table) => $table->dropColumn(['cover_url', 'phone', 'address']));
    }
};
