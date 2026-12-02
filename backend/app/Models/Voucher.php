<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Voucher extends Model
{
    use HasUlids;
    protected $fillable = ['code', 'type', 'discount_type', 'discount_value', 'min_order_value', 'max_discount', 'usage_limit', 'usage_per_user', 'used_count', 'starts_at', 'expires_at', 'status', 'shop_id', 'created_by'];
    protected function casts(): array { return ['discount_value' => 'integer', 'min_order_value' => 'integer', 'max_discount' => 'integer', 'usage_limit' => 'integer', 'usage_per_user' => 'integer', 'used_count' => 'integer', 'starts_at' => 'datetime', 'expires_at' => 'datetime']; }
    public function shop(): BelongsTo { return $this->belongsTo(Shop::class); }
    public function usages(): HasMany { return $this->hasMany(VoucherUsage::class); }
}
