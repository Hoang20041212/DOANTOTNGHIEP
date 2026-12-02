<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table): void {
            $table->string('role', 20)->default('user')->after('account_status');
            $table->text('suspension_reason')->nullable()->after('role');
            $table->timestamp('suspended_until')->nullable()->after('suspension_reason');
            $table->index(['role', 'account_status']);
            $table->index(['account_status', 'suspended_until']);
        });

        Schema::table('reports', function (Blueprint $table): void {
            $table->foreignUlid('reviewed_by')->nullable()->after('status')->constrained('users')->nullOnDelete();
            $table->timestamp('reviewed_at')->nullable()->after('reviewed_by');
            $table->string('resolution', 80)->nullable()->after('reviewed_at');
            $table->text('internal_note')->nullable()->after('resolution');
        });

        foreach (['posts', 'comments', 'moments', 'products'] as $tableName) {
            Schema::table($tableName, function (Blueprint $table): void {
                $table->foreignUlid('removed_by')->nullable()->constrained('users')->nullOnDelete();
                $table->timestamp('removed_at')->nullable();
                $table->text('removal_reason')->nullable();
            });
        }

        Schema::table('moments', fn (Blueprint $table) => $table->softDeletes());
        Schema::table('shops', function (Blueprint $table): void {
            $table->foreignUlid('moderated_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('moderated_at')->nullable();
            $table->text('moderation_reason')->nullable();
        });

        Schema::create('user_warnings', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('user_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('issued_by')->constrained('users')->restrictOnDelete();
            $table->text('reason');
            $table->string('target_type', 40)->nullable();
            $table->ulid('target_id')->nullable();
            $table->boolean('is_private')->default(false);
            $table->timestamps();
            $table->index(['user_id', 'created_at']);
        });

        Schema::create('user_restrictions', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('user_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('issued_by')->constrained('users')->restrictOnDelete();
            $table->string('type', 20);
            $table->text('reason');
            $table->timestamp('starts_at')->useCurrent();
            $table->timestamp('expires_at')->nullable();
            $table->timestamp('revoked_at')->nullable();
            $table->foreignUlid('revoked_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamps();
            $table->index(['user_id', 'type', 'expires_at']);
        });

        Schema::create('audit_logs', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('actor_user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->string('actor_role', 20);
            $table->string('action', 80);
            $table->string('target_type', 50)->nullable();
            $table->string('target_id', 64)->nullable();
            $table->json('metadata')->nullable();
            $table->string('ip_address', 45)->nullable();
            $table->timestamp('created_at')->useCurrent();
            $table->index(['actor_user_id', 'created_at']);
            $table->index(['action', 'created_at']);
            $table->index(['target_type', 'target_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('audit_logs');
        Schema::dropIfExists('user_restrictions');
        Schema::dropIfExists('user_warnings');
        Schema::table('shops', fn (Blueprint $table) => $table->dropColumn(['moderated_by', 'moderated_at', 'moderation_reason']));
        Schema::table('moments', fn (Blueprint $table) => $table->dropSoftDeletes());
        foreach (['posts', 'comments', 'moments', 'products'] as $tableName) {
            Schema::table($tableName, fn (Blueprint $table) => $table->dropColumn(['removed_by', 'removed_at', 'removal_reason']));
        }
        Schema::table('reports', fn (Blueprint $table) => $table->dropColumn(['reviewed_by', 'reviewed_at', 'resolution', 'internal_note']));
        Schema::table('users', fn (Blueprint $table) => $table->dropColumn(['role', 'suspension_reason', 'suspended_until']));
    }
};
