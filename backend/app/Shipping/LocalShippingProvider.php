<?php

namespace App\Shipping;

use App\Contracts\ShippingProvider;
use App\Models\Address;
use App\Models\Order;
use App\Models\Shop;

class LocalShippingProvider implements ShippingProvider
{
    public function name(): string { return 'local'; }

    public function quote(Address $address, Shop $shop, array $items, string $serviceCode): array
    {
        $rules = config('services.shipping.local');
        abort_unless(isset($rules[$serviceCode]), 422, 'INVALID_SHIPPING_SERVICE');
        $rule = $rules[$serviceCode];
        return ['provider' => 'local', 'service_code' => $serviceCode, 'name' => $rule['name'], 'fee' => (int) $rule['fee'], 'estimated_days' => $rule['estimated_days']];
    }

    public function createShipment(Order $order, string $serviceCode): array
    {
        $quote = $this->quote($order->shippingAddress, $order->shop, $order->items->all(), $serviceCode);
        return [...$quote, 'tracking_code' => 'LUME-'.strtoupper(substr((string) $order->id, -10)), 'status' => 'ready', 'estimated_delivery' => now()->addDays((int) explode('-', $quote['estimated_days'])[1])];
    }

    public function track(string $trackingCode): array { return ['tracking_code' => $trackingCode, 'status' => 'shipping']; }
}
