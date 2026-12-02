<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;

class Post extends Model
{
    use HasFactory, HasUlids, SoftDeletes;

    protected $fillable = ['author_id', 'content', 'visibility', 'shared_post_id', 'post_type', 'repost_key', 'reposts_count', 'is_pinned', 'pinned_at', 'edited_at'];

    protected function casts(): array
    {
        return ['is_pinned' => 'boolean', 'reposts_count' => 'integer', 'pinned_at' => 'datetime', 'edited_at' => 'datetime'];
    }

    public function author(): BelongsTo
    {
        return $this->belongsTo(User::class, 'author_id');
    }

    public function sharedPost(): BelongsTo
    {
        return $this->belongsTo(self::class, 'shared_post_id')->withTrashed();
    }

    public function shares(): HasMany
    {
        return $this->hasMany(self::class, 'shared_post_id');
    }

    public function hashtags(): BelongsToMany
    {
        return $this->belongsToMany(Hashtag::class, 'post_hashtags')->withPivot('created_at');
    }

    public function mentions(): HasMany
    {
        return $this->hasMany(Mention::class, 'source_id')->where('source_type', 'post');
    }

    public function media(): HasMany
    {
        return $this->hasMany(PostMedia::class)->orderBy('sort_order');
    }

    public function comments(): HasMany
    {
        return $this->hasMany(Comment::class);
    }

    public function likedBy(): BelongsToMany
    {
        return $this->belongsToMany(User::class, 'post_likes')->withPivot('created_at');
    }

    public function savedBy(): BelongsToMany
    {
        return $this->belongsToMany(User::class, 'saved_posts')->withPivot('created_at');
    }
}
