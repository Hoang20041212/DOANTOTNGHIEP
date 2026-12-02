<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('hashtags', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('name', 80);
            $table->string('normalized_name', 80)->unique();
            $table->timestamps();
        });

        Schema::create('post_hashtags', function (Blueprint $table): void {
            $table->foreignUlid('post_id')->constrained('posts')->cascadeOnDelete();
            $table->foreignUlid('hashtag_id')->constrained('hashtags')->cascadeOnDelete();
            $table->timestamp('created_at')->useCurrent();
            $table->primary(['post_id', 'hashtag_id']);
            $table->index(['hashtag_id', 'created_at']);
        });

        Schema::create('mentions', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('source_type', 20);
            $table->ulid('source_id');
            $table->foreignUlid('mentioned_user_id')->constrained('users')->cascadeOnDelete();
            $table->timestamps();
            $table->unique(['source_type', 'source_id', 'mentioned_user_id'], 'mentions_source_user_unique');
            $table->index(['mentioned_user_id', 'created_at']);
        });

        Schema::create('search_histories', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('user_id')->constrained('users')->cascadeOnDelete();
            $table->string('query', 100);
            $table->string('normalized_query', 100);
            $table->string('search_type', 20)->default('all');
            $table->timestamp('last_searched_at');
            $table->timestamps();
            $table->unique(['user_id', 'normalized_query', 'search_type'], 'search_history_user_query_type_unique');
            $table->index(['user_id', 'last_searched_at']);
        });

        Schema::create('suggestion_dismissals', function (Blueprint $table): void {
            $table->foreignUlid('user_id')->constrained('users')->cascadeOnDelete();
            $table->foreignUlid('dismissed_user_id')->constrained('users')->cascadeOnDelete();
            $table->timestamp('expires_at');
            $table->timestamps();
            $table->primary(['user_id', 'dismissed_user_id']);
            $table->index(['user_id', 'expires_at']);
        });

        Schema::table('posts', function (Blueprint $table): void {
            $table->string('post_type', 20)->default('normal')->after('shared_post_id')->index();
            $table->string('repost_key', 64)->nullable()->after('post_type')->unique();
            $table->unsignedInteger('reposts_count')->default(0)->after('repost_key');
            $table->index(['shared_post_id', 'post_type']);
        });

        Schema::table('messages', function (Blueprint $table): void {
            $table->foreignUlid('shared_post_id')->nullable()->after('media_id')->constrained('posts')->nullOnDelete();
            $table->index(['shared_post_id', 'created_at']);
        });

        $this->backfillHashtags();
    }

    private function backfillHashtags(): void
    {
        DB::table('posts')->whereNull('deleted_at')->whereNotNull('content')->orderBy('id')->chunk(200, function ($posts): void {
            foreach ($posts as $post) {
                preg_match_all('/(?<![\p{L}\p{N}_])#([\p{L}\p{N}_]{1,50})/u', (string) $post->content, $matches);
                foreach (array_slice(array_values(array_unique($matches[1] ?? [])), 0, 20) as $name) {
                    $normalized = mb_strtolower($name, 'UTF-8');
                    $hashtagId = DB::table('hashtags')->where('normalized_name', $normalized)->value('id');
                    if (! $hashtagId) {
                        $hashtagId = (string) str()->ulid();
                        DB::table('hashtags')->insert(['id' => $hashtagId, 'name' => $name, 'normalized_name' => $normalized, 'created_at' => now(), 'updated_at' => now()]);
                    }
                    DB::table('post_hashtags')->insertOrIgnore(['post_id' => $post->id, 'hashtag_id' => $hashtagId, 'created_at' => now()]);
                }
            }
        });
    }

    public function down(): void
    {
        Schema::table('messages', function (Blueprint $table): void {
            $table->dropConstrainedForeignId('shared_post_id');
        });
        Schema::table('posts', function (Blueprint $table): void {
            $table->dropIndex(['shared_post_id', 'post_type']);
            $table->dropUnique(['repost_key']);
            $table->dropColumn(['post_type', 'repost_key', 'reposts_count']);
        });
        Schema::dropIfExists('suggestion_dismissals');
        Schema::dropIfExists('search_histories');
        Schema::dropIfExists('mentions');
        Schema::dropIfExists('post_hashtags');
        Schema::dropIfExists('hashtags');
    }
};
