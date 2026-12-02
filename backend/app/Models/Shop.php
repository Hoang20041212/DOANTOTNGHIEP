<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;

class Shop extends Model
{
    use HasUlids, SoftDeletes;

    protected $fillable = ['owner_user_id', 'name', 'slug', 'logo_url', 'cover_url', 'description', 'phone', 'address', 'rating', 'status', 'shipping_provider_mappings'];

    protected function casts(): array
    {
        return ['rating' => 'float', 'shipping_provider_mappings' => 'array'];
    }

    public function owner(): BelongsTo
    {
        return $this->belongsTo(User::class, 'owner_user_id');
    }

    public function products(): HasMany
    {
        return $this->hasMany(Product::class);
    }

    public function orders(): HasMany
    {
        return $this->hasMany(Order::class);
    }
}
