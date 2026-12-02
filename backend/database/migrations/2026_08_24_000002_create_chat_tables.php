<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table): void {
            $table->timestamp('last_active_at')->nullable()->after('account_status')->index();
        });

        Schema::create('conversations', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('type', 20)->default('direct');
            $table->string('direct_key', 53)->nullable()->unique();
            $table->ulid('last_message_id')->nullable();
            $table->timestamps();
        });

        Schema::create('conversation_members', function (Blueprint $table): void {
            $table->foreignUlid('conversation_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('user_id')->constrained()->restrictOnDelete();
            $table->timestamp('joined_at');
            $table->ulid('last_read_message_id')->nullable();
            $table->boolean('is_muted')->default(false);
            $table->timestamps();
            $table->primary(['conversation_id', 'user_id']);
            $table->index(['user_id', 'conversation_id']);
        });

        Schema::create('messages', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('conversation_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('sender_id')->constrained('users')->restrictOnDelete();
            $table->string('type', 20);
            $table->text('content')->nullable();
            $table->ulid('reply_to_message_id')->nullable();
            $table->foreignUlid('media_id')->nullable()->constrained('post_media')->restrictOnDelete();
            $table->timestamps();
            $table->softDeletes();
            $table->index(['conversation_id', 'created_at', 'id']);
            $table->index('sender_id');
        });

        Schema::create('message_reactions', function (Blueprint $table): void {
            $table->foreignUlid('message_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('user_id')->constrained()->restrictOnDelete();
            $table->string('reaction', 20);
            $table->timestamp('created_at');
            $table->primary(['message_id', 'user_id']);
        });

        Schema::table('messages', function (Blueprint $table): void {
            $table->foreign('reply_to_message_id')->references('id')->on('messages')->nullOnDelete();
        });
        Schema::table('conversations', function (Blueprint $table): void {
            $table->foreign('last_message_id')->references('id')->on('messages')->nullOnDelete();
        });
        Schema::table('conversation_members', function (Blueprint $table): void {
            $table->foreign('last_read_message_id')->references('id')->on('messages')->nullOnDelete();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('message_reactions');
        Schema::table('conversation_members', fn (Blueprint $table) => $table->dropForeign(['last_read_message_id']));
        Schema::table('conversations', fn (Blueprint $table) => $table->dropForeign(['last_message_id']));
        Schema::table('messages', fn (Blueprint $table) => $table->dropForeign(['reply_to_message_id']));
        Schema::dropIfExists('messages');
        Schema::dropIfExists('conversation_members');
        Schema::dropIfExists('conversations');
        Schema::table('users', fn (Blueprint $table) => $table->dropColumn('last_active_at'));
    }
};
