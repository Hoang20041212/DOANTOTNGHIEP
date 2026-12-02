<?php

namespace App\Payments;

use App\Contracts\PaymentGateway;
use App\Exceptions\PaymentGatewayException;
use App\Models\Payment;
use Illuminate\Http\Request;

class VnPayPaymentGateway implements PaymentGateway
{
    public function provider(): string
    {
        return 'vnpay';
    }

    public function createPayment(Payment $payment, Request $request): GatewayResult
    {
        $config = config('services.vnpay');
        $this->assertConfigured($config);
        $timezone = new \DateTimeZone('Asia/Ho_Chi_Minh');
        $now = new \DateTimeImmutable('now', $timezone);
        $reference = $payment->id;
        $params = [
            'vnp_Version' => '2.1.0',
            'vnp_Command' => 'pay',
            'vnp_TmnCode' => $config['tmn_code'],
            'vnp_Amount' => (string) ($payment->amount * 100),
            'vnp_CurrCode' => 'VND',
            'vnp_TxnRef' => $reference,
            'vnp_OrderInfo' => 'Thanh toan don '.$payment->order->order_code,
            'vnp_OrderType' => 'other',
            'vnp_Locale' => 'vn',
            'vnp_ReturnUrl' => $config['return_url'],
            'vnp_IpAddr' => $request->ip() ?: '127.0.0.1',
            'vnp_CreateDate' => $now->format('YmdHis'),
            'vnp_ExpireDate' => $now->modify('+'.config('services.payment.timeout_minutes', 15).' minutes')->format('YmdHis'),
        ];
        ksort($params);
        $query = http_build_query($params, '', '&', PHP_QUERY_RFC1738);
        $url = rtrim($config['payment_url'], '?').'?'.$query.'&vnp_SecureHash='.hash_hmac('sha512', $query, $config['hash_secret']);

        return new GatewayResult($reference, $url, $params);
    }

    public function verifyCallback(array $payload): VerifiedCallback
    {
        $config = config('services.vnpay');
        $this->assertConfigured($config);
        $secureHash = (string) ($payload['vnp_SecureHash'] ?? '');
        $params = array_filter($payload, fn ($key) => str_starts_with((string) $key, 'vnp_') && ! in_array($key, ['vnp_SecureHash', 'vnp_SecureHashType'], true), ARRAY_FILTER_USE_KEY);
        ksort($params);
        $raw = http_build_query($params, '', '&', PHP_QUERY_RFC1738);
        if ($secureHash === '' || ! hash_equals(hash_hmac('sha512', $raw, $config['hash_secret']), $secureHash)) {
            throw new PaymentGatewayException('Chữ ký VNPay không hợp lệ.', 'INVALID_SIGNATURE', 200);
        }

        return new VerifiedCallback(
            (string) ($params['vnp_TxnRef'] ?? ''),
            isset($params['vnp_TransactionNo']) ? (string) $params['vnp_TransactionNo'] : null,
            intdiv((int) ($params['vnp_Amount'] ?? 0), 100),
            ($params['vnp_ResponseCode'] ?? '') === '00' && ($params['vnp_TransactionStatus'] ?? '') === '00',
            in_array((string) ($params['vnp_ResponseCode'] ?? ''), ['24', '75'], true),
            $params,
        );
    }

    public function queryTransaction(Payment $payment): array
    {
        return ['supported' => false, 'reason' => 'prepared_for_future'];
    }

    private function assertConfigured(array $config): void
    {
        foreach (['tmn_code', 'hash_secret', 'payment_url', 'return_url'] as $key) {
            if (empty($config[$key])) {
                throw new PaymentGatewayException('VNPay chưa được cấu hình.', 'PAYMENT_GATEWAY_NOT_CONFIGURED', 503);
            }
        }
    }
}
