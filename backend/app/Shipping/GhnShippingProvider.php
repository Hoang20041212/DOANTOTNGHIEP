<?php

namespace App\Shipping;

use App\Contracts\ShippingProvider;
use App\Exceptions\PaymentGatewayException;
use App\Models\Address;
use App\Models\Order;
use App\Models\Shop;
use Illuminate\Support\Facades\Http;

class GhnShippingProvider implements ShippingProvider
{
    public function name(): string { return 'ghn'; }
    private function headers(): array { return ['Token' => (string) config('services.ghn.token'), 'ShopId' => (string) config('services.ghn.shop_id')]; }
    private function configured(): void { if (!config('services.ghn.token') || !config('services.ghn.shop_id')) throw new PaymentGatewayException('GHN chưa được cấu hình.', 'SHIPPING_PROVIDER_NOT_CONFIGURED', 503); }

    public function quote(Address $address, Shop $shop, array $items, string $serviceCode): array
    {
        $this->configured();
        $mapping = $address->provider_mappings['ghn'] ?? [];
        if (empty($mapping['district_id']) || empty($mapping['ward_code'])) throw new PaymentGatewayException('Địa chỉ chưa được ánh xạ GHN.', 'SHIPPING_ADDRESS_MAPPING_REQUIRED', 422);
        $body = ['service_type_id' => $serviceCode === 'express' ? 2 : 5, 'to_district_id' => (int) $mapping['district_id'], 'to_ward_code' => (string) $mapping['ward_code'], 'weight' => max(100, count($items) * 500), 'insurance_value' => min(5000000, collect($items)->sum(fn ($pair) => $pair[1]->price * $pair[0]->quantity))];
        $response = Http::withHeaders($this->headers())->post(rtrim(config('services.ghn.endpoint'), '/').'/shiip/public-api/v2/shipping-order/fee', $body)->throw()->json('data');
        return ['provider' => 'ghn', 'service_code' => $serviceCode, 'name' => $serviceCode === 'express' ? 'GHN Nhanh' : 'GHN Tiêu chuẩn', 'fee' => (int) $response['total'], 'estimated_days' => $serviceCode === 'express' ? '1-2' : '3-5'];
    }

    public function createShipment(Order $order, string $serviceCode): array
    {
        $this->configured();
        throw new PaymentGatewayException('GHN create shipment cần origin mapping.', 'SHIPPING_ORIGIN_MAPPING_REQUIRED', 422);
    }
    public function track(string $trackingCode): array
    {
        $this->configured();
        $data = Http::withHeaders($this->headers())->post(rtrim(config('services.ghn.endpoint'), '/').'/shiip/public-api/v2/shipping-order/detail', ['order_code' => $trackingCode])->throw()->json('data');
        return ['tracking_code' => $trackingCode, 'status' => $data['status'] ?? 'pending', 'raw' => $data];
    }
}
