<?php

namespace App\Payments;

final readonly class VerifiedCallback
{
    public function __construct(
        public string $providerRequestId,
        public ?string $providerTransactionId,
        public int $amount,
        public bool $successful,
        public bool $cancelled,
        public array $response,
    ) {}
}
