<?php

namespace App\Payments;

use App\Contracts\PaymentGateway;
use App\Exceptions\PaymentGatewayException;
use App\Models\Payment;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;

class MomoPaymentGateway implements PaymentGateway
{
    public function provider(): string
    {
        return 'momo';
    }

    public function createPayment(Payment $payment, Request $request): GatewayResult
    {
        $config = config('services.momo');
        $this->assertConfigured($config);
        $requestId = (string) Str::ulid();
        $gatewayOrderId = 'LUME_'.$payment->id;
        $data = [
            'partnerCode' => $config['partner_code'],
            'requestType' => 'captureWallet',
            'ipnUrl' => $config['ipn_url'],
            'redirectUrl' => $config['return_url'],
            'orderId' => $gatewayOrderId,
            'amount' => (string) $payment->amount,
            'orderInfo' => 'Thanh toan don '.$payment->order->order_code,
            'requestId' => $requestId,
            'extraData' => '',
            'lang' => 'vi',
        ];
        $data['signature'] = hash_hmac('sha256', $this->createSignatureData($data, $config['access_key']), $config['secret_key']);

        $response = Http::asJson()->acceptJson()->timeout(35)->post($config['endpoint'], $data);
        $body = $response->json() ?: [];
        if (! $response->successful() || (int) ($body['resultCode'] ?? -1) !== 0 || empty($body['payUrl'])) {
            throw new PaymentGatewayException('MoMo không thể khởi tạo giao dịch.', 'MOMO_CREATE_FAILED');
        }

        return new GatewayResult($requestId, (string) $body['payUrl'], $this->sanitize([...$body, 'gateway_order_id' => $gatewayOrderId]));
    }

    public function verifyCallback(array $payload): VerifiedCallback
    {
        $config = config('services.momo');
        $this->assertConfigured($config);
        $required = ['partnerCode', 'orderId', 'requestId', 'amount', 'orderInfo', 'orderType', 'transId', 'resultCode', 'message', 'payType', 'responseTime', 'extraData', 'signature'];
        foreach ($required as $key) {
            if (! array_key_exists($key, $payload)) {
                throw new PaymentGatewayException('Chữ ký MoMo không hợp lệ.', 'INVALID_SIGNATURE', 400);
            }
        }
        $raw = 'accessKey='.$config['access_key'].'&amount='.$payload['amount'].'&extraData='.$payload['extraData'].'&message='.$payload['message'].'&orderId='.$payload['orderId'].'&orderInfo='.$payload['orderInfo'].'&orderType='.$payload['orderType'].'&partnerCode='.$payload['partnerCode'].'&payType='.$payload['payType'].'&requestId='.$payload['requestId'].'&responseTime='.$payload['responseTime'].'&resultCode='.$payload['resultCode'].'&transId='.$payload['transId'];
        $expected = hash_hmac('sha256', $raw, $config['secret_key']);
        if (! hash_equals($expected, (string) $payload['signature']) || $payload['partnerCode'] !== $config['partner_code']) {
            throw new PaymentGatewayException('Chữ ký MoMo không hợp lệ.', 'INVALID_SIGNATURE', 400);
        }
        $resultCode = (int) $payload['resultCode'];

        return new VerifiedCallback(
            (string) $payload['requestId'],
            isset($payload['transId']) ? (string) $payload['transId'] : null,
            (int) $payload['amount'],
            $resultCode === 0,
            in_array($resultCode, [1006, 1007], true),
            $this->sanitize($payload),
        );
    }

    public function queryTransaction(Payment $payment): array
    {
        return ['supported' => false, 'reason' => 'prepared_for_future'];
    }

    private function createSignatureData(array $data, string $accessKey): string
    {
        return 'accessKey='.$accessKey.'&amount='.$data['amount'].'&extraData='.$data['extraData'].'&ipnUrl='.$data['ipnUrl'].'&orderId='.$data['orderId'].'&orderInfo='.$data['orderInfo'].'&partnerCode='.$data['partnerCode'].'&redirectUrl='.$data['redirectUrl'].'&requestId='.$data['requestId'].'&requestType='.$data['requestType'];
    }

    private function assertConfigured(array $config): void
    {
        foreach (['partner_code', 'access_key', 'secret_key', 'endpoint', 'return_url', 'ipn_url'] as $key) {
            if (empty($config[$key])) {
                throw new PaymentGatewayException('MoMo chưa được cấu hình.', 'PAYMENT_GATEWAY_NOT_CONFIGURED', 503);
            }
        }
    }

    private function sanitize(array $data): array
    {
        unset($data['signature'], $data['accessKey'], $data['secretKey']);

        return $data;
    }
}
