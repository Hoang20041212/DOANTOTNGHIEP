<?php

namespace App\Payments;

final readonly class GatewayResult
{
    public function __construct(
        public string $providerRequestId,
        public string $paymentUrl,
        public array $response,
    ) {}
}
