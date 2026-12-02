<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void
    {
        Schema::table('refresh_tokens', function (Blueprint $table) {
            $table->timestamp('last_active_at')->nullable();
            $table->timestamp('session_created_at')->nullable();
            $table->string('device_name', 120)->nullable();
        });
        Schema::create('account_challenges', function (Blueprint $table) {
            $table->string('id', 64)->primary();
            $table->foreignUlid('user_id')->constrained();
            $table->string('purpose', 30);
            $table->string('token_hash', 64);
            $table->timestamp('expires_at');
            $table->unique(['user_id', 'purpose']);
        });
        Schema::create('oauth_identities', function (Blueprint $table) {
            $table->id();
            $table->foreignUlid('user_id')->constrained();
            $table->string('provider', 20);
            $table->string('subject');
            $table->unique(['provider', 'subject']);
        });
    }
    public function down(): void
    {
        Schema::dropIfExists('oauth_identities');
        Schema::dropIfExists('account_challenges');
        Schema::table('refresh_tokens', fn (Blueprint $table) => $table->dropColumn(['last_active_at', 'session_created_at', 'device_name']));
    }
};
