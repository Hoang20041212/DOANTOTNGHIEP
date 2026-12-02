<?php

namespace App\Contracts;

use App\Models\Address;
use App\Models\Order;
use App\Models\Shop;

interface ShippingProvider
{
    public function name(): string;
    public function quote(Address $address, Shop $shop, array $items, string $serviceCode): array;
    public function createShipment(Order $order, string $serviceCode): array;
    public function track(string $trackingCode): array;
}
