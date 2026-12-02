<?php

namespace App\Contracts;

use App\Models\Payment;
use App\Payments\GatewayResult;
use App\Payments\VerifiedCallback;
use Illuminate\Http\Request;

interface PaymentGateway
{
    public function provider(): string;

    public function createPayment(Payment $payment, Request $request): GatewayResult;

    public function verifyCallback(array $payload): VerifiedCallback;

    public function queryTransaction(Payment $payment): array;
}
