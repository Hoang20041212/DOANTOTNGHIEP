<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;

class Product extends Model
{
    use HasUlids, SoftDeletes;

    protected $fillable = ['shop_id', 'category_id', 'name', 'slug', 'description', 'price', 'original_price', 'stock', 'sold_count', 'rating', 'status'];

    protected function casts(): array
    {
        return ['price' => 'integer', 'original_price' => 'integer', 'stock' => 'integer', 'sold_count' => 'integer', 'rating' => 'float'];
    }

    public function shop(): BelongsTo
    {
        return $this->belongsTo(Shop::class);
    }

    public function category(): BelongsTo
    {
        return $this->belongsTo(ProductCategory::class, 'category_id');
    }

    public function media(): BelongsToMany
    {
        return $this->belongsToMany(PostMedia::class, 'product_media', 'product_id', 'media_id')->withPivot('sort_order')->orderByPivot('sort_order');
    }

    public function favoritedBy(): BelongsToMany
    {
        return $this->belongsToMany(User::class, 'product_favorites')->withPivot('created_at');
    }

    public function cartItems(): HasMany
    {
        return $this->hasMany(CartItem::class);
    }
}
