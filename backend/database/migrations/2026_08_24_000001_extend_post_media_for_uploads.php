<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('post_media', function (Blueprint $table): void {
            $table->foreignUlid('user_id')->nullable()->after('id')->constrained('users')->nullOnDelete();
            $table->string('provider', 30)->nullable()->after('type');
            $table->string('public_id')->nullable()->after('provider');
            $table->string('mime_type', 100)->nullable()->after('duration');
            $table->unsignedBigInteger('size')->nullable()->after('mime_type');
            $table->string('status', 30)->default('attached_post')->after('size');
            $table->index(['user_id', 'status', 'created_at']);
            $table->unique(['provider', 'public_id']);
        });

        Schema::table('moments', function (Blueprint $table): void {
            $table->foreignUlid('media_id')->nullable()->after('user_id')->constrained('post_media')->restrictOnDelete();
            $table->index(['media_id', 'expires_at']);
        });
    }

    public function down(): void
    {
        Schema::table('moments', function (Blueprint $table): void {
            $table->dropForeign(['media_id']);
            $table->dropIndex(['media_id', 'expires_at']);
            $table->dropColumn('media_id');
        });
        Schema::table('post_media', function (Blueprint $table): void {
            $table->dropForeign(['user_id']);
            $table->dropIndex(['user_id', 'status', 'created_at']);
            $table->dropUnique(['provider', 'public_id']);
            $table->dropColumn(['user_id', 'provider', 'public_id', 'mime_type', 'size', 'status']);
        });
    }
};
