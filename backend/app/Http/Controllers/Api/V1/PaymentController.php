<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\PaymentStatus;
use App\Exceptions\PaymentGatewayException;
use App\Http\Controllers\Controller;
use App\Http\Resources\PaymentResource;
use App\Models\Order;
use App\Models\Payment;
use App\Services\PaymentService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;

class PaymentController extends Controller
{
    public function store(Request $request, Order $order, PaymentService $service): JsonResponse
    {
        abort_unless($order->user_id === $request->user()->id, 404);
        $data = $request->validate(['provider' => ['required', 'in:momo,vnpay']]);
        $payment = $service->create($order, $data['provider'], $request);

        return ApiResponse::success((new PaymentResource($payment))->resolve($request), 'Đã tạo giao dịch thanh toán', 201);
    }

    public function show(Request $request, Payment $payment): JsonResponse
    {
        abort_unless($payment->user_id === $request->user()->id || $payment->order()->where('user_id', $request->user()->id)->exists(), 404);

        return ApiResponse::success((new PaymentResource($payment))->resolve($request));
    }

    public function retry(Request $request, Order $order, PaymentService $service): JsonResponse
    {
        return $this->store($request, $order, $service);
    }

    public function momoIpn(Request $request, PaymentService $service): JsonResponse
    {
        $service->handleCallback('momo', $request->all());

        return response()->json(['resultCode' => 0, 'message' => 'success']);
    }

    public function vnpayIpn(Request $request, PaymentService $service): JsonResponse
    {
        try {
            $payment = $service->handleCallback('vnpay', $request->all());

            return response()->json(['RspCode' => '00', 'Message' => $payment->status === PaymentStatus::Paid ? 'Confirm Success' : 'Confirm Failed']);
        } catch (PaymentGatewayException $exception) {
            $code = match ($exception->apiCode) {
                'INVALID_SIGNATURE' => '97',
                'PAYMENT_NOT_FOUND' => '01',
                'AMOUNT_MISMATCH' => '04',
                'ORDER_ALREADY_PAID' => '02',
                default => '99',
            };

            return response()->json(['RspCode' => $code, 'Message' => $exception->apiCode]);
        }
    }

    public function returnRedirect(Request $request): RedirectResponse
    {
        $frontend = rtrim((string) config('services.payment.frontend_return_url'), '/');
        $reference = (string) ($request->input('requestId') ?: $request->input('vnp_TxnRef') ?: '');
        $payment = Payment::query()->where('provider_request_id', $reference)->first();
        $query = http_build_query(['payment_id' => $payment?->id]);

        return redirect()->away($frontend.'/payment/result?'.$query);
    }
}
