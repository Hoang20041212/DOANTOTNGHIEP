<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('notifications', function (Blueprint $table): void {
            $table->string('category', 30)->default('system')->after('type');
            $table->string('group_key', 160)->nullable()->after('reference_id');
            $table->string('priority', 16)->default('normal')->after('group_key');
            $table->timestamp('pushed_at')->nullable()->after('read_at');
            $table->index(['user_id', 'is_read', 'created_at']);
            $table->index(['user_id', 'category', 'created_at']);
            $table->index(['user_id', 'group_key']);
        });

        DB::table('notifications')->whereIn('type', ['follow'])->update(['category' => 'followers']);
        DB::table('notifications')->whereIn('type', ['post_like'])->update(['category' => 'social_interactions']);
        DB::table('notifications')->whereIn('type', ['post_comment', 'comment_reply'])->update(['category' => 'comments_replies']);
        DB::table('notifications')->whereIn('type', ['message', 'group_message', 'group_member_added'])->update(['category' => 'messages']);
        DB::table('notifications')->where('type', 'like', 'moment_%')->update(['category' => 'moments']);
        DB::table('notifications')->where(fn ($q) => $q->where('type', 'like', 'order_%')->orWhere('type', 'like', 'seller_%')->orWhere('type', 'like', 'payment_%')->orWhere('type', 'like', 'shipment_%'))->update(['category' => 'orders_shopping']);

        Schema::create('notification_preferences', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('user_id')->unique()->constrained()->cascadeOnDelete();
            $table->boolean('social_interactions')->default(true);
            $table->boolean('followers')->default(true);
            $table->boolean('comments_replies')->default(true);
            $table->boolean('messages')->default(true);
            $table->boolean('moments')->default(true);
            $table->boolean('orders_shopping')->default(true);
            $table->boolean('push_enabled')->default(true);
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('notification_preferences');
        Schema::table('notifications', function (Blueprint $table): void {
            $table->dropIndex(['user_id', 'is_read', 'created_at']);
            $table->dropIndex(['user_id', 'category', 'created_at']);
            $table->dropIndex(['user_id', 'group_key']);
            $table->dropColumn(['category', 'group_key', 'priority', 'pushed_at']);
        });
    }
};
