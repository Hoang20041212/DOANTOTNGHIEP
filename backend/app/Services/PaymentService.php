<?php

namespace App\Services;

use App\Contracts\PaymentGateway;
use App\Enums\PaymentProvider;
use App\Enums\PaymentStatus;
use App\Exceptions\PaymentGatewayException;
use App\Models\CheckoutGroup;
use App\Models\Order;
use App\Models\Payment;
use App\Payments\MomoPaymentGateway;
use App\Payments\VnPayPaymentGateway;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;

class PaymentService
{
    private array $gateways;
    public function __construct(MomoPaymentGateway $momo, VnPayPaymentGateway $vnpay, private readonly NotificationService $notifications, private readonly CommerceReservationService $reservations, private readonly VoucherService $vouchers)
    { $this->gateways = [$momo->provider() => $momo, $vnpay->provider() => $vnpay]; }

    public function create(Order $order, string $provider, Request $request): Payment
    {
        if ($order->payment_method !== $provider || ! isset($this->gateways[$provider])) throw new PaymentGatewayException('Phương thức thanh toán không hợp lệ.', 'INVALID_PROVIDER', 422);
        $payment = DB::transaction(function () use ($order, $provider): Payment {
            $order = Order::query()->with('checkoutGroup.orders')->lockForUpdate()->findOrFail($order->id);
            $group = $order->checkoutGroup;
            if ($group && $group->user_id !== $order->user_id) throw new PaymentGatewayException('Checkout không hợp lệ.', 'PAYMENT_MAPPING_MISMATCH', 422);
            if (($group?->status === 'paid') || $order->payment_status === 'paid') throw new PaymentGatewayException('Đơn hàng đã được thanh toán.', 'ORDER_ALREADY_PAID', 409);
            if ($order->status === 'cancelled') {
                if (! $group || ! str_starts_with((string) $order->cancel_reason, 'Payment ')) throw new PaymentGatewayException('Đơn hàng đã bị hủy.', 'ORDER_NOT_PAYABLE', 422);
                $this->reservations->reReserveGroup($group);
            }
            $pending = Payment::query()->when($group, fn ($q) => $q->where('checkout_group_id', $group->id), fn ($q) => $q->where('order_id', $order->id))->whereIn('status', [PaymentStatus::Pending, PaymentStatus::Processing])->exists();
            if ($pending) throw new PaymentGatewayException('Đơn hàng đang có giao dịch chờ xử lý.', 'PAYMENT_ALREADY_PENDING', 409);
            $amount = $group?->total_amount ?? $order->total_amount;
            $payment = Payment::create(['order_id' => $order->id, 'checkout_group_id' => $group?->id, 'user_id' => $order->user_id, 'provider' => PaymentProvider::from($provider), 'amount' => $amount, 'currency' => 'VND', 'status' => PaymentStatus::Pending, 'expires_at' => now()->addMinutes((int) config('services.payment.timeout_minutes', 15))]);
            $payment->update(['transaction_ref' => $payment->id]);
            return $payment->load('order');
        }, 3);
        try {
            $result = $this->gateways[$provider]->createPayment($payment, $request);
            $payment->update(['provider_request_id' => $result->providerRequestId, 'payment_url' => $result->paymentUrl, 'request_payload' => ['provider' => $provider, 'transaction_ref' => $payment->transaction_ref, 'amount' => $payment->amount, 'currency' => 'VND'], 'raw_response' => $result->response, 'response_payload' => $result->response, 'status' => PaymentStatus::Processing]);
        } catch (\Throwable $exception) {
            DB::transaction(function () use ($payment): void { $payment->update(['status' => PaymentStatus::Failed, 'failed_at' => now()]); $this->releaseFor($payment, 'Payment gateway initialization failed'); });
            throw $exception;
        }
        return $payment->fresh();
    }

    public function handleCallback(string $provider, array $payload): Payment
    {
        $gateway = $this->gateways[$provider] ?? throw new PaymentGatewayException('Provider không hợp lệ.', 'INVALID_PROVIDER', 422);
        $verified = $gateway->verifyCallback($payload); $becamePaid = false; $becameFailed = false;
        $payment = DB::transaction(function () use ($provider, $verified, &$becamePaid, &$becameFailed): Payment {
            $payment = Payment::query()->where('provider', $provider)->where('provider_request_id', $verified->providerRequestId)->lockForUpdate()->first();
            if (! $payment) throw new PaymentGatewayException('Không tìm thấy giao dịch.', 'PAYMENT_NOT_FOUND', 404);
            $order = Order::query()->lockForUpdate()->findOrFail($payment->order_id);
            $group = $payment->checkout_group_id ? CheckoutGroup::query()->lockForUpdate()->findOrFail($payment->checkout_group_id) : null;
            $expected = $group?->total_amount ?? $order->total_amount;
            if ($verified->amount !== $payment->amount || $verified->amount !== $expected) { Log::warning('Payment callback amount mismatch', ['provider' => $provider, 'payment_id' => $payment->id, 'received_amount' => $verified->amount]); throw new PaymentGatewayException('Số tiền giao dịch không khớp.', 'AMOUNT_MISMATCH', 422); }
            if ($provider === 'momo' && ($payment->raw_response['gateway_order_id'] ?? null) !== ($verified->response['orderId'] ?? null)) throw new PaymentGatewayException('Giao dịch không khớp đơn hàng.', 'PAYMENT_MAPPING_MISMATCH', 422);
            if ($payment->status === PaymentStatus::Paid || in_array($payment->status, [PaymentStatus::Failed, PaymentStatus::Cancelled, PaymentStatus::Expired], true)) return $payment;
            if ($verified->providerTransactionId && Payment::query()->where('provider_transaction_id', $verified->providerTransactionId)->whereKeyNot($payment->id)->exists()) throw new PaymentGatewayException('Mã giao dịch provider đã được sử dụng.', 'DUPLICATE_PROVIDER_TRANSACTION', 409);
            $updates = ['provider_transaction_id' => $verified->providerTransactionId, 'response_payload' => $verified->response, 'raw_response' => [...($payment->raw_response ?? []), 'callback' => $verified->response]];
            if ($verified->successful) {
                $payment->update($updates + ['status' => PaymentStatus::Paid, 'paid_at' => now(), 'failed_at' => null]);
                $orders = $group ? $group->orders()->get() : collect([$order]);
                foreach ($orders as $item) $item->update(['payment_status' => 'paid', 'status' => 'confirmed']);
                if ($group) { $group->update(['status' => 'paid']); $this->vouchers->consume($group); }
                Payment::query()->when($group, fn ($q) => $q->where('checkout_group_id', $group->id), fn ($q) => $q->where('order_id', $order->id))->whereKeyNot($payment->id)->whereIn('status', [PaymentStatus::Pending, PaymentStatus::Processing])->update(['status' => PaymentStatus::Cancelled, 'failed_at' => now()]);
                $becamePaid = true;
            } else {
                $status = $verified->cancelled ? PaymentStatus::Cancelled : PaymentStatus::Failed;
                $payment->update($updates + ['status' => $status, 'failed_at' => now()]);
                $this->releaseFor($payment, $verified->cancelled ? 'Payment cancelled' : 'Payment failed'); $becameFailed = true;
            }
            return $payment->fresh();
        }, 3);
        if ($becamePaid) $this->notifyPaid($payment);
        if ($becameFailed) $this->notifications->create($this->recipientId($payment), null, 'payment_failed', 'payment', $payment->id, 'Thanh toán không thành công', 'Giao dịch không thành công; tồn kho và voucher đã được hoàn lại.', ['order_id' => $payment->order_id], true);
        Log::info('Payment callback processed', ['provider' => $provider, 'payment_id' => $payment->id, 'status' => $payment->status->value]);
        return $payment;
    }

    public function expirePending(): int
    {
        $count = 0;
        Payment::query()->whereIn('status', [PaymentStatus::Pending, PaymentStatus::Processing])->where('expires_at', '<=', now())->pluck('id')->each(function (string $id) use (&$count): void {
            $expired = DB::transaction(function () use ($id, &$count): ?Payment {
                $payment = Payment::query()->lockForUpdate()->find($id);
                if (! $payment || ! in_array($payment->status, [PaymentStatus::Pending, PaymentStatus::Processing], true)) return null;
                $payment->update(['status' => PaymentStatus::Expired, 'failed_at' => now()]); $this->releaseFor($payment, 'Payment expired'); $count++; return $payment;
            }, 3);
            if ($expired) $this->notifications->create($this->recipientId($expired), null, 'payment_expired', 'payment', $expired->id, 'Thanh toán hết hạn', 'Tồn kho và voucher đã được hoàn lại.', ['order_id' => $expired->order_id], true);
        });
        return $count;
    }

    private function releaseFor(Payment $payment, string $reason): void
    {
        if ($payment->checkout_group_id) $this->reservations->releaseGroup(CheckoutGroup::query()->lockForUpdate()->findOrFail($payment->checkout_group_id), $reason);
        else $this->reservations->releaseOrder(Order::query()->with('items')->lockForUpdate()->findOrFail($payment->order_id), $reason);
    }
    private function notifyPaid(Payment $payment): void
    {
        $orders = $payment->checkout_group_id ? Order::query()->where('checkout_group_id', $payment->checkout_group_id)->with('shop')->get() : collect([$payment->order()->with('shop')->first()]);
        $this->notifications->create($this->recipientId($payment), null, 'payment_success', 'payment', $payment->id, 'Thanh toán thành công', 'Thanh toán đã được backend xác minh.', ['order_id' => $payment->order_id, 'payment_id' => $payment->id], true);
        foreach ($orders as $order) if ($order?->shop?->owner_user_id) $this->notifications->create($order->shop->owner_user_id, null, 'seller_paid_order', 'order', $order->id, 'Đơn hàng đã thanh toán', "Đơn {$order->order_code} đã thanh toán thành công.", ['payment_id' => $payment->id], true);
    }
    private function recipientId(Payment $payment): string { return $payment->user_id ?: (string) Order::query()->whereKey($payment->order_id)->value('user_id'); }
}
