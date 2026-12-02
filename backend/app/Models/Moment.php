<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\SoftDeletes;

class Moment extends Model
{
    use HasFactory, HasUlids, SoftDeletes;

    protected $fillable = ['user_id', 'media_id', 'media_url', 'media_type', 'caption', 'visibility', 'expires_at', 'view_count'];

    protected function casts(): array
    {
        return ['expires_at' => 'datetime', 'view_count' => 'integer'];
    }

    protected static function booted(): void
    {
        static::creating(fn (self $moment) => $moment->expires_at ??= now()->addDay());
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function media(): BelongsTo
    {
        return $this->belongsTo(PostMedia::class, 'media_id');
    }

    public function viewers(): BelongsToMany
    {
        return $this->belongsToMany(User::class, 'moment_views', 'moment_id', 'viewer_id')->withPivot('viewed_at');
    }

    public function reactions(): BelongsToMany
    {
        return $this->belongsToMany(User::class, 'moment_reactions')->withPivot('reaction')->withTimestamps();
    }
}
