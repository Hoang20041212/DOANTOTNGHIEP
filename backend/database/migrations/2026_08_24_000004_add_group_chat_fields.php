<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('conversations', function (Blueprint $table): void {
            $table->string('name', 80)->nullable()->after('direct_key');
            $table->text('description')->nullable()->after('name');
            $table->text('avatar_url')->nullable()->after('description');
            $table->foreignUlid('avatar_media_id')->nullable()->after('avatar_url')->constrained('post_media')->nullOnDelete();
            $table->foreignUlid('created_by')->nullable()->after('avatar_media_id')->constrained('users')->nullOnDelete();
        });

        Schema::table('conversation_members', function (Blueprint $table): void {
            $table->string('role', 20)->default('member')->after('user_id')->index();
        });

        DB::table('conversation_members')->update(['role' => 'member']);
    }

    public function down(): void
    {
        Schema::table('conversation_members', function (Blueprint $table): void {
            $table->dropIndex(['role']);
            $table->dropColumn('role');
        });
        Schema::table('conversations', function (Blueprint $table): void {
            $table->dropConstrainedForeignId('created_by');
            $table->dropConstrainedForeignId('avatar_media_id');
            $table->dropColumn(['name', 'description', 'avatar_url']);
        });
    }
};
