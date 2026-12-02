<?php

namespace App\Services;

use App\Contracts\ShippingProvider;
use App\Models\Address;
use App\Models\Order;
use App\Models\Shipment;
use App\Shipping\GhnShippingProvider;
use App\Shipping\LocalShippingProvider;
use Illuminate\Support\Facades\DB;

class ShippingService
{
    private array $providers;
    public function __construct(LocalShippingProvider $local, GhnShippingProvider $ghn) { $this->providers = ['local' => $local, 'ghn' => $ghn]; }
    public function provider(): ShippingProvider { return $this->providers[config('services.shipping.provider', 'local')] ?? $this->providers['local']; }
    public function quote(Address $address, $shop, array $items, string $service): array { return $this->provider()->quote($address, $shop, $items, $service); }
    public function options(Address $address, $groups): array
    {
        return collect(['standard', 'express'])->map(function (string $service) use ($address, $groups): array {
            $shops = collect($groups)->map(fn ($items, $shopId) => $this->quote($address, $items[0][1]->shop, $items, $service));
            return ['service_code' => $service, 'name' => $service === 'express' ? 'Nhanh' : 'Tiêu chuẩn', 'total_fee' => $shops->sum('fee'), 'estimated_days' => $shops->pluck('estimated_days')->unique()->implode(', '), 'shops' => $shops->values()];
        })->values()->all();
    }
    public function create(Order $order): Shipment
    {
        return DB::transaction(function () use ($order): Shipment {
            $order = Order::with(['shop', 'items.product', 'shippingAddress'])->lockForUpdate()->findOrFail($order->id);
            if ($order->shipment) return $order->shipment;
            abort_unless(in_array($order->status, ['confirmed', 'processing'], true), 422, 'ORDER_NOT_READY_FOR_SHIPMENT');
            abort_if($order->payment_method !== 'cod' && $order->payment_status !== 'paid', 422, 'PAYMENT_REQUIRED');
            $result = $this->provider()->createShipment($order, $order->shipping_method);
            $shipment = Shipment::create(['order_id' => $order->id, 'provider' => $result['provider'], 'service_code' => $result['service_code'], 'tracking_code' => $result['tracking_code'], 'shipping_fee' => $order->shipping_fee, 'status' => $result['status'], 'provider_payload' => $result, 'estimated_delivery' => $result['estimated_delivery']]);
            $order->update(['status' => 'shipping']);
            return $shipment;
        }, 3);
    }
}
