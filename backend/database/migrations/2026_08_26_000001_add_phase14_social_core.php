<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table): void {
            $table->boolean('is_private')->default(false)->after('is_verified');
            $table->string('message_privacy', 20)->default('everyone')->after('is_private');
            $table->string('default_moment_visibility', 20)->default('public')->after('message_privacy');
            $table->boolean('show_activity_status')->default(true)->after('default_moment_visibility');
        });
        Schema::table('posts', function (Blueprint $table): void {
            $table->boolean('is_pinned')->default(false)->after('visibility');
            $table->timestamp('pinned_at')->nullable()->after('is_pinned');
            $table->timestamp('edited_at')->nullable()->after('pinned_at');
            $table->index(['author_id', 'is_pinned', 'pinned_at']);
        });
        Schema::table('moments', function (Blueprint $table): void {
            $table->string('visibility', 20)->default('public')->after('caption');
        });
        Schema::create('hidden_posts', function (Blueprint $table): void {
            $table->foreignUlid('user_id')->constrained('users')->cascadeOnDelete();
            $table->foreignUlid('post_id')->constrained('posts')->cascadeOnDelete();
            $table->timestamp('created_at')->useCurrent();
            $table->primary(['user_id', 'post_id']);
        });
        Schema::create('blocked_users', function (Blueprint $table): void {
            $table->foreignUlid('blocker_id')->constrained('users')->cascadeOnDelete();
            $table->foreignUlid('blocked_id')->constrained('users')->cascadeOnDelete();
            $table->timestamp('created_at')->useCurrent();
            $table->primary(['blocker_id', 'blocked_id']);
        });
        Schema::create('reports', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('reporter_id')->constrained('users')->cascadeOnDelete();
            $table->string('target_type', 30);
            $table->ulid('target_id');
            $table->string('reason', 40);
            $table->text('description')->nullable();
            $table->string('status', 20)->default('pending');
            $table->timestamps();
            $table->unique(['reporter_id', 'target_type', 'target_id']);
            $table->index(['target_type', 'target_id']);
            $table->index(['status', 'created_at']);
        });
        Schema::create('moment_views', function (Blueprint $table): void {
            $table->foreignUlid('moment_id')->constrained('moments')->cascadeOnDelete();
            $table->foreignUlid('viewer_id')->constrained('users')->cascadeOnDelete();
            $table->timestamp('viewed_at')->useCurrent();
            $table->primary(['moment_id', 'viewer_id']);
            $table->index(['moment_id', 'viewed_at']);
        });
        Schema::create('moment_reactions', function (Blueprint $table): void {
            $table->foreignUlid('moment_id')->constrained('moments')->cascadeOnDelete();
            $table->foreignUlid('user_id')->constrained('users')->cascadeOnDelete();
            $table->string('reaction', 16);
            $table->timestamps();
            $table->primary(['moment_id', 'user_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('moment_reactions'); Schema::dropIfExists('moment_views'); Schema::dropIfExists('reports');
        Schema::dropIfExists('blocked_users'); Schema::dropIfExists('hidden_posts');
        Schema::table('moments', fn (Blueprint $table) => $table->dropColumn('visibility'));
        Schema::table('posts', function (Blueprint $table): void { $table->dropIndex(['author_id', 'is_pinned', 'pinned_at']); $table->dropColumn(['is_pinned', 'pinned_at', 'edited_at']); });
        Schema::table('users', fn (Blueprint $table) => $table->dropColumn(['is_private', 'message_privacy', 'default_moment_visibility', 'show_activity_status']));
    }
};
