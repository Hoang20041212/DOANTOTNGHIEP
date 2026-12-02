<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class VoucherUsage extends Model
{
    use HasUlids;
    protected $fillable = ['voucher_id', 'user_id', 'checkout_group_id', 'order_id', 'status', 'discount_amount', 'reserved_at', 'consumed_at', 'released_at'];
    protected function casts(): array { return ['discount_amount' => 'integer', 'reserved_at' => 'datetime', 'consumed_at' => 'datetime', 'released_at' => 'datetime']; }
    public function voucher(): BelongsTo { return $this->belongsTo(Voucher::class); }
    public function checkoutGroup(): BelongsTo { return $this->belongsTo(CheckoutGroup::class); }
}
