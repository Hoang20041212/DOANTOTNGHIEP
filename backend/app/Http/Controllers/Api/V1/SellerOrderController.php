<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\OrderResource;
use App\Models\Order;
use App\Models\Product;
use App\Models\Shop;
use App\Services\NotificationService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;

class SellerOrderController extends Controller
{
    private const TRANSITIONS = [
        'pending' => ['confirmed', 'cancelled'],
        'confirmed' => ['processing', 'cancelled'],
        'processing' => ['shipping', 'cancelled'],
        'shipping' => ['delivered'],
        'delivered' => [],
        'cancelled' => [],
    ];

    public function index(Request $request): JsonResponse
    {
        $request->validate(['status' => ['nullable', Rule::in(array_keys(self::TRANSITIONS))], 'page' => ['nullable', 'integer', 'min:1']]);
        $shop = Shop::query()->where('owner_user_id', $request->user()->id)->firstOrFail();
        $query = Order::query()->where('shop_id', $shop->id)->with(['shop.owner'])->withSum('items', 'quantity')->latest();
        if ($status = $request->query('status')) $query->where('status', $status);
        $page = $query->paginate(20);

        return ApiResponse::success(OrderResource::collection($page->items())->resolve($request), meta: [
            'current_page' => $page->currentPage(), 'last_page' => $page->lastPage(), 'has_more' => $page->hasMorePages(),
        ]);
    }

    public function show(Request $request, Order $order): JsonResponse
    {
        $this->owns($request, $order);

        return ApiResponse::success((new OrderResource($order->load(['shop.owner', 'items', 'payments'])))->resolve($request));
    }

    public function update(Request $request, Order $order, NotificationService $notifications): JsonResponse
    {
        $this->owns($request, $order);
        $data = $request->validate([
            'status' => ['required', Rule::in(array_keys(self::TRANSITIONS))],
            'reason' => ['required_if:status,cancelled', 'nullable', 'string', 'min:3', 'max:1000'],
        ]);
        try {
            $order = DB::transaction(function () use ($order, $data): Order {
                $locked = Order::query()->lockForUpdate()->findOrFail($order->id);
                if ($locked->payment_method !== 'cod' && $locked->payment_status !== 'paid' && $data['status'] !== 'cancelled') {
                    throw new \DomainException('PAYMENT_REQUIRED');
                }
                if (! in_array($data['status'], self::TRANSITIONS[$locked->status] ?? [], true)) {
                    throw new \DomainException('INVALID_ORDER_STATUS_TRANSITION');
                }
                if ($data['status'] === 'cancelled') $this->restoreStock($locked);
                $locked->update([
                    'status' => $data['status'],
                    'cancel_reason' => $data['status'] === 'cancelled' ? $data['reason'] : $locked->cancel_reason,
                ]);
                return $locked;
            }, 3);
        } catch (\DomainException $exception) {
            if ($exception->getMessage() === 'PAYMENT_REQUIRED') {
                return ApiResponse::error('Đơn online chưa được thanh toán.', 'PAYMENT_REQUIRED', 422);
            }
            return ApiResponse::error('Không thể chuyển đơn sang trạng thái đã chọn.', 'INVALID_ORDER_STATUS_TRANSITION', 422);
        }

        return ApiResponse::success((new OrderResource($order->load(['shop.owner', 'items', 'payments'])))->resolve($request));
    }

    private function restoreStock(Order $order): void
    {
        if ($order->stock_restored_at) return;
        $order->load('items');
        $products = Product::withTrashed()->whereIn('id', $order->items->pluck('product_id')->filter())->lockForUpdate()->get()->keyBy('id');
        foreach ($order->items as $item) {
            if ($product = $products->get($item->product_id)) {
                $product->increment('stock', $item->quantity);
                $product->decrement('sold_count', min($product->sold_count, $item->quantity));
            }
        }
        $order->forceFill(['stock_restored_at' => now()])->save();
    }

    private function owns(Request $request, Order $order): void
    {
        abort_unless($order->shop()->where('owner_user_id', $request->user()->id)->exists(), 404);
    }
}
