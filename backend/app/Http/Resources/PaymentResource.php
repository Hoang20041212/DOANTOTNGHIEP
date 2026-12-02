<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class PaymentResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'order_id' => $this->order_id,
            'checkout_group_id' => $this->checkout_group_id,
            'provider' => $this->provider->value,
            'status' => $this->status->value,
            'amount' => (int) $this->amount,
            'currency' => $this->currency,
            'transaction_ref' => $this->transaction_ref,
            'payment_url' => $this->payment_url,
            'paid_at' => $this->paid_at?->toISOString(),
            'failed_at' => $this->failed_at?->toISOString(),
            'expires_at' => $this->expires_at?->toISOString(),
            'created_at' => $this->created_at?->toISOString(),
        ];
    }
}
