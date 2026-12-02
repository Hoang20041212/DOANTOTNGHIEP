<?php

namespace App\Exceptions;

use RuntimeException;

class PaymentGatewayException extends RuntimeException
{
    public function __construct(
        string $message,
        public readonly string $apiCode = 'PAYMENT_GATEWAY_ERROR',
        public readonly int $httpStatus = 502,
    ) {
        parent::__construct($message);
    }
}
