<?php

namespace App\Services;

use App\Models\CheckoutGroup;
use App\Models\Order;
use App\Models\Product;

class CommerceReservationService
{
    public function __construct(private readonly VoucherService $vouchers) {}

    public function releaseGroup(CheckoutGroup $group, string $reason): void
    {
        $orders = Order::query()->where('checkout_group_id', $group->id)->with('items')->lockForUpdate()->get();
        foreach ($orders as $order) $this->releaseOrder($order, $reason);
        $this->vouchers->release($group);
        $group->update(['status' => 'cancelled']);
    }

    public function releaseOrder(Order $order, string $reason): void
    {
        if ($order->stock_restored_at) return;
        $order->loadMissing('items');
        $products = Product::withTrashed()->whereIn('id', $order->items->pluck('product_id')->filter())->lockForUpdate()->get()->keyBy('id');
        foreach ($order->items as $item) if ($product = $products->get($item->product_id)) {
            $product->increment('stock', $item->quantity);
            $product->decrement('sold_count', min($product->sold_count, $item->quantity));
        }
        $updates = ['stock_restored_at' => now(), 'status' => 'cancelled', 'cancel_reason' => $reason];
        if (str_starts_with($reason, 'Payment ')) $updates['payment_status'] = 'failed';
        $order->forceFill($updates)->save();
    }

    public function reReserveGroup(CheckoutGroup $group): void
    {
        $orders = Order::query()->where('checkout_group_id', $group->id)->with('items')->lockForUpdate()->get();
        foreach ($orders as $order) {
            if (! $order->stock_restored_at) continue;
            $products = Product::withTrashed()->whereIn('id', $order->items->pluck('product_id')->filter())->lockForUpdate()->get()->keyBy('id');
            foreach ($order->items as $item) {
                $product = $products->get($item->product_id);
                if (! $product || $product->stock < $item->quantity || $product->status !== 'active') throw new \DomainException('OUT_OF_STOCK');
                $product->decrement('stock', $item->quantity); $product->increment('sold_count', $item->quantity);
            }
            $order->update(['stock_restored_at' => null, 'status' => 'pending', 'cancel_reason' => null, 'payment_status' => 'pending']);
        }
        $this->vouchers->reReserve($group);
        $group->update(['status' => 'pending']);
    }
}
