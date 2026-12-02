<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('conversation_members', function (Blueprint $table): void {
            $table->ulid('last_delivered_message_id')->nullable()->after('last_read_message_id');
            $table->foreign('last_delivered_message_id')->references('id')->on('messages')->nullOnDelete();
        });

        DB::table('conversation_members')
            ->whereNotNull('last_read_message_id')
            ->update(['last_delivered_message_id' => DB::raw('last_read_message_id')]);
    }

    public function down(): void
    {
        Schema::table('conversation_members', function (Blueprint $table): void {
            $table->dropForeign(['last_delivered_message_id']);
            $table->dropColumn('last_delivered_message_id');
        });
    }
};
