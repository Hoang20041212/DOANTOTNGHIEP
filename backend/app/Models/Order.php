<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class Order extends Model
{
    use HasUlids;

    protected $fillable = ['user_id', 'shop_id', 'checkout_group_id', 'order_code', 'status', 'cancel_reason', 'stock_restored_at', 'subtotal', 'shipping_fee', 'discount_amount', 'total_amount', 'shipping_address_id', 'shipping_address_snapshot', 'shipping_method', 'payment_method', 'payment_status'];

    protected function casts(): array
    {
        return ['subtotal' => 'integer', 'shipping_fee' => 'integer', 'discount_amount' => 'integer', 'total_amount' => 'integer', 'shipping_address_snapshot' => 'array', 'stock_restored_at' => 'datetime'];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function shippingAddress(): BelongsTo { return $this->belongsTo(Address::class, 'shipping_address_id'); }

    public function items(): HasMany
    {
        return $this->hasMany(OrderItem::class);
    }

    public function shop(): BelongsTo
    {
        return $this->belongsTo(Shop::class);
    }

    public function checkoutGroup(): BelongsTo { return $this->belongsTo(CheckoutGroup::class); }

    public function shipment(): HasOne { return $this->hasOne(Shipment::class); }

    public function payments(): HasMany
    {
        return $this->hasMany(Payment::class);
    }
}
