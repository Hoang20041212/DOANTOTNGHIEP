<?php

namespace App\Models;

use App\Enums\PaymentProvider;
use App\Enums\PaymentStatus;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Payment extends Model
{
    use HasUlids;

    protected $fillable = [
        'order_id', 'checkout_group_id', 'user_id', 'provider', 'provider_transaction_id', 'provider_request_id', 'transaction_ref',
        'amount', 'currency', 'status', 'payment_url', 'request_payload', 'raw_response', 'response_payload',
        'paid_at', 'failed_at', 'expires_at', 'refund_amount', 'refund_status', 'refund_reason', 'provider_refund_ref',
    ];

    protected function casts(): array
    {
        return [
            'provider' => PaymentProvider::class,
            'status' => PaymentStatus::class,
            'amount' => 'integer',
            'raw_response' => 'array',
            'request_payload' => 'array',
            'response_payload' => 'array',
            'refund_amount' => 'integer',
            'paid_at' => 'datetime',
            'failed_at' => 'datetime',
            'expires_at' => 'datetime',
        ];
    }

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class);
    }

    public function checkoutGroup(): BelongsTo { return $this->belongsTo(CheckoutGroup::class); }

    public function user(): BelongsTo { return $this->belongsTo(User::class); }
}
