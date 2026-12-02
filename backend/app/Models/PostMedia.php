<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;

class PostMedia extends Model
{
    use HasUlids;

    protected $table = 'post_media';

    protected $fillable = ['user_id', 'post_id', 'type', 'provider', 'public_id', 'url', 'thumbnail_url', 'width', 'height', 'duration', 'mime_type', 'size', 'status', 'sort_order'];

    protected function casts(): array
    {
        return ['width' => 'integer', 'height' => 'integer', 'duration' => 'float', 'size' => 'integer'];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function post(): BelongsTo
    {
        return $this->belongsTo(Post::class);
    }

    public function products(): BelongsToMany
    {
        return $this->belongsToMany(Product::class, 'product_media', 'media_id', 'product_id');
    }
}
