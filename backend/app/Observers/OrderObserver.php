<?php

namespace App\Observers;

use App\Models\Order;
use App\Services\NotificationService;

class OrderObserver
{
    public function __construct(private NotificationService $notifications) {}

    public function updated(Order $order): void
    {
        if (! $order->wasChanged('status')) {
            return;
        }

        $label = match ($order->status) {
            'confirmed' => 'đã được xác nhận',
            'processing' => 'đang được xử lý',
            'shipping' => 'đang được giao',
            'delivered' => 'đã giao thành công',
            'cancelled' => 'đã được hủy',
            default => "đã chuyển sang trạng thái {$order->status}",
        };
        $this->notifications->create($order->user_id, null, 'order_'.$order->status, 'order', $order->id, 'Cập nhật đơn hàng', "Đơn {$order->order_code} {$label}", ['status' => $order->status], true);
    }
}
