<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class CheckoutGroup extends Model
{
    use HasUlids;
    protected $fillable = ['user_id', 'code', 'payment_method', 'status', 'subtotal', 'shipping_fee', 'discount_amount', 'total_amount', 'voucher_code'];
    protected function casts(): array { return ['subtotal' => 'integer', 'shipping_fee' => 'integer', 'discount_amount' => 'integer', 'total_amount' => 'integer']; }
    public function user(): BelongsTo { return $this->belongsTo(User::class); }
    public function orders(): HasMany { return $this->hasMany(Order::class); }
    public function payments(): HasMany { return $this->hasMany(Payment::class); }
    public function voucherUsages(): HasMany { return $this->hasMany(VoucherUsage::class); }
}
