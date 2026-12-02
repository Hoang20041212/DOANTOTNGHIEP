<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class OrderResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'checkout_group_id' => $this->checkout_group_id,
            'order_code' => $this->order_code,
            'status' => $this->status,
            'cancel_reason' => $this->cancel_reason,
            'shop' => new ShopResource($this->whenLoaded('shop')),
            'subtotal' => (int) $this->subtotal,
            'shipping_fee' => (int) $this->shipping_fee,
            'discount_amount' => (int) $this->discount_amount,
            'total_amount' => (int) $this->total_amount,
            'shipping_method' => $this->shipping_method,
            'shipping_address' => $this->shipping_address_snapshot,
            'payment_method' => $this->payment_method,
            'payment_status' => $this->payment_status,
            'payment' => $this->whenLoaded('payments', function () use ($request) {
                $payment = $this->payments->sortByDesc('created_at')->first();

                return $payment ? (new PaymentResource($payment))->resolve($request) : null;
            }),
            'shipment' => $this->whenLoaded('shipment', fn () => $this->shipment ? [
                'id' => $this->shipment->id, 'provider' => $this->shipment->provider,
                'service_code' => $this->shipment->service_code, 'tracking_code' => $this->shipment->tracking_code,
                'shipping_fee' => (int) $this->shipment->shipping_fee, 'status' => $this->shipment->status,
                'estimated_delivery' => $this->shipment->estimated_delivery?->toISOString(),
                'shipped_at' => $this->shipment->shipped_at?->toISOString(), 'delivered_at' => $this->shipment->delivered_at?->toISOString(),
            ] : null),
            'item_count' => $this->relationLoaded('items') ? $this->items->sum('quantity') : (int) ($this->items_sum_quantity ?? 0),
            'items' => $this->whenLoaded('items', fn () => $this->items->map(fn ($item) => [
                'id' => $item->id,
                'product_id' => $item->product_id,
                'shop_id' => $item->shop_id,
                'product_name' => $item->product_name,
                'product_image' => $item->product_image,
                'unit_price' => (int) $item->unit_price,
                'quantity' => (int) $item->quantity,
                'total_price' => (int) $item->total_price,
            ])->values()),
            'created_at' => $this->created_at?->toISOString(),
            'updated_at' => $this->updated_at?->toISOString(),
        ];
    }
}
