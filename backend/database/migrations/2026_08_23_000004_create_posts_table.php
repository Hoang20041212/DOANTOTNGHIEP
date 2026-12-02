<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('posts', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('author_id')->constrained('users')->restrictOnDelete();
            $table->text('content')->nullable();
            $table->string('visibility', 20)->default('public');
            $table->ulid('shared_post_id')->nullable();
            $table->timestamps();
            $table->softDeletes();

            $table->foreign('shared_post_id')->references('id')->on('posts')->nullOnDelete();
            $table->index(['author_id', 'created_at']);
            $table->index('created_at');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('posts');
    }
};
