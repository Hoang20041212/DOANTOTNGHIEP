<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('users', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('username', 30)->unique();
            $table->string('email')->unique();
            $table->string('password');
            $table->string('display_name', 100);
            $table->text('avatar_url')->nullable();
            $table->text('cover_url')->nullable();
            $table->text('bio')->nullable();
            $table->string('location', 120)->nullable();
            $table->string('website')->nullable();
            $table->boolean('is_verified')->default(false);
            $table->string('account_status', 20)->default('active');
            $table->timestamp('email_verified_at')->nullable();
            $table->timestamps();
            $table->softDeletes();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('users');
    }
};
