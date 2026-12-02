<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Models\Shipment;
use App\Services\NotificationService;
use App\Services\ShippingService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class ShipmentController extends Controller
{
    public function store(Request $request, Order $order, ShippingService $shipping, NotificationService $notifications): JsonResponse
    {
        abort_unless($order->shop()->where('owner_user_id', $request->user()->id)->exists(), 404);
        $alreadyCreated = $order->shipment()->exists();
        $shipment = $shipping->create($order);
        if (! $alreadyCreated) $notifications->create($order->user_id, $request->user(), 'shipment_created', 'order', $order->id, 'Đơn hàng đang được giao', "Mã vận đơn {$shipment->tracking_code}", ['shipment_id' => $shipment->id, 'tracking_code' => $shipment->tracking_code], true);
        return ApiResponse::success($this->payload($shipment), status: $alreadyCreated ? 200 : 201);
    }
    public function show(Request $request, Order $order): JsonResponse
    {
        abort_unless($order->user_id === $request->user()->id || $order->shop()->where('owner_user_id', $request->user()->id)->exists(), 404);
        $shipment = $order->shipment()->firstOrFail(); return ApiResponse::success($this->payload($shipment));
    }
    public function webhook(Request $request, NotificationService $notifications): JsonResponse
    {
        $secret = (string) config('services.shipping.webhook_secret');
        $expected = hash_hmac('sha256', $request->getContent(), $secret);
        if ($secret === '' || ! hash_equals($expected, (string) $request->header('X-Lume-Signature'))) return ApiResponse::error('Webhook không hợp lệ.', 'INVALID_SIGNATURE', 401);
        $data = $request->validate(['tracking_code' => ['required', 'string'], 'status' => ['required', 'in:pending,ready,picked_up,shipping,delivered,failed,returned,cancelled']]);
        DB::transaction(function () use ($data, $notifications): void {
            $shipment = Shipment::query()->where('tracking_code', $data['tracking_code'])->lockForUpdate()->firstOrFail();
            if ($shipment->status === $data['status']) return;
            $updates = ['status' => $data['status']]; if ($data['status'] === 'shipping') $updates['shipped_at'] = now(); if ($data['status'] === 'delivered') $updates['delivered_at'] = now(); $shipment->update($updates);
            $orderStatus = match ($data['status']) { 'shipping', 'picked_up' => 'shipping', 'delivered' => 'delivered', 'cancelled', 'returned', 'failed' => 'cancelled', default => null };
            if ($orderStatus) $shipment->order()->update(['status' => $orderStatus]);
            $notifications->create($shipment->order->user_id, null, 'shipment_'.$data['status'], 'order', $shipment->order_id, 'Cập nhật vận chuyển', "Vận đơn {$shipment->tracking_code}: {$data['status']}", ['shipment_id' => $shipment->id], true);
        });
        return ApiResponse::success(['accepted' => true]);
    }
    private function payload(Shipment $shipment): array { return ['id' => $shipment->id, 'order_id' => $shipment->order_id, 'provider' => $shipment->provider, 'service_code' => $shipment->service_code, 'tracking_code' => $shipment->tracking_code, 'shipping_fee' => $shipment->shipping_fee, 'status' => $shipment->status, 'estimated_delivery' => $shipment->estimated_delivery?->toISOString(), 'shipped_at' => $shipment->shipped_at?->toISOString(), 'delivered_at' => $shipment->delivered_at?->toISOString()]; }
}
