<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\OrderResource;
use App\Models\Address;
use App\Models\CartItem;
use App\Models\CheckoutGroup;
use App\Models\Order;
use App\Models\Product;
use App\Services\CommerceReservationService;
use App\Services\NotificationService;
use App\Services\ShippingService;
use App\Services\VoucherService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class OrderController extends Controller
{
    public function store(Request $request, NotificationService $notifications, ShippingService $shipping, VoucherService $vouchers): JsonResponse
    {
        $data = $request->validate([
            'address_id' => ['required', 'ulid'], 'shipping_method' => ['required', 'in:standard,express'],
            'payment_method' => ['required', 'in:cod,momo,vnpay'], 'voucher_code' => ['nullable', 'string', 'max:60'],
            'cart_item_ids' => ['required', 'array', 'min:1'], 'cart_item_ids.*' => ['required', 'ulid', 'distinct'],
        ]);
        $address = Address::query()->where('user_id', $request->user()->id)->find($data['address_id']);
        if (! $address) return ApiResponse::error('Địa chỉ giao hàng không hợp lệ.', 'INVALID_ADDRESS', 422);

        try {
            [$group, $orders] = DB::transaction(function () use ($request, $data, $address, $shipping, $vouchers): array {
                $items = CartItem::query()->whereIn('id', $data['cart_item_ids'])->whereHas('cart', fn ($q) => $q->where('user_id', $request->user()->id))->get();
                if ($items->count() !== count($data['cart_item_ids'])) throw ValidationException::withMessages(['cart_item_ids' => ['Giỏ hàng không hợp lệ.']]);
                $products = Product::withTrashed()->whereIn('id', $items->pluck('product_id'))->with(['shop.owner', 'media'])->lockForUpdate()->get()->keyBy('id');
                $grouped = [];
                foreach ($items as $item) {
                    $product = $products->get($item->product_id);
                    if (! $product || $product->trashed() || $product->status !== 'active' || $product->shop?->status !== 'active' || $product->shop?->owner?->account_status !== 'active' || ! $product->shop?->owner?->is_verified) throw new \DomainException('PRODUCT_UNAVAILABLE');
                    if ($item->quantity < 1) throw new \DomainException('INVALID_QUANTITY');
                    if ($product->stock < $item->quantity) throw new \DomainException('OUT_OF_STOCK:'.$product->stock);
                    $grouped[$product->shop_id][] = [$item, $product];
                }
                $subtotals = collect($grouped)->map(fn ($pairs) => collect($pairs)->sum(fn ($pair) => $pair[1]->price * $pair[0]->quantity))->all();
                $discount = $vouchers->calculate($data['voucher_code'] ?? null, $request->user(), $subtotals, true);
                $quotes = collect($grouped)->map(fn ($pairs) => $shipping->quote($address, $pairs[0][1]->shop, $pairs, $data['shipping_method']));
                $group = CheckoutGroup::create([
                    'user_id' => $request->user()->id, 'code' => 'CHK-'.Str::upper(Str::random(12)), 'payment_method' => $data['payment_method'], 'status' => 'pending',
                    'subtotal' => array_sum($subtotals), 'shipping_fee' => $quotes->sum('fee'), 'discount_amount' => $discount['discount'],
                    'total_amount' => array_sum($subtotals) + $quotes->sum('fee') - $discount['discount'], 'voucher_code' => $discount['code'],
                ]);
                $vouchers->reserve($discount, $request->user(), $group);
                $created = [];
                foreach ($grouped as $shopId => $pairs) {
                    $subtotal = $subtotals[$shopId]; $fee = (int) $quotes[$shopId]['fee']; $shopDiscount = (int) ($discount['by_shop'][$shopId] ?? 0);
                    $order = Order::create([
                        'user_id' => $request->user()->id, 'shop_id' => $shopId, 'checkout_group_id' => $group->id,
                        'order_code' => $this->orderCode(), 'status' => 'pending', 'subtotal' => $subtotal, 'shipping_fee' => $fee,
                        'discount_amount' => $shopDiscount, 'total_amount' => $subtotal + $fee - $shopDiscount,
                        'shipping_address_id' => $address->id, 'shipping_address_snapshot' => $address->only(['receiver_name', 'phone', 'province', 'district', 'ward', 'address_line']),
                        'shipping_method' => $data['shipping_method'], 'payment_method' => $data['payment_method'], 'payment_status' => 'pending',
                    ]);
                    foreach ($pairs as [$item, $product]) {
                        $firstMedia = $product->media->first();
                        $order->items()->create(['product_id' => $product->id, 'shop_id' => $product->shop_id, 'product_name' => $product->name, 'product_image' => $firstMedia?->thumbnail_url ?: $firstMedia?->url, 'unit_price' => $product->price, 'quantity' => $item->quantity, 'total_price' => $product->price * $item->quantity]);
                        $product->decrement('stock', $item->quantity); $product->increment('sold_count', $item->quantity);
                    }
                    if ($data['payment_method'] === 'cod') $order->payments()->create(['user_id' => $request->user()->id, 'checkout_group_id' => $group->id, 'provider' => 'cod', 'amount' => $order->total_amount, 'currency' => 'VND', 'status' => 'pending']);
                    $created[] = $order->load(['shop.owner', 'items', 'shipment']);
                }
                if ($data['payment_method'] === 'cod') { $vouchers->consume($group); $group->update(['status' => 'confirmed']); }
                CartItem::query()->whereIn('id', $items->pluck('id'))->delete();
                return [$group, $created];
            }, 3);
        } catch (\DomainException $exception) {
            [$code, $value] = array_pad(explode(':', $exception->getMessage(), 2), 2, null);
            $messages = ['OUT_OF_STOCK' => "Sản phẩm chỉ còn {$value} sản phẩm trong kho.", 'INVALID_QUANTITY' => 'Số lượng không hợp lệ.', 'VOUCHER_INVALID' => 'Mã giảm giá không hợp lệ.', 'VOUCHER_EXPIRED' => 'Mã giảm giá đã hết hạn.', 'VOUCHER_NOT_STARTED' => 'Mã giảm giá chưa bắt đầu.', 'VOUCHER_USAGE_LIMIT' => 'Mã giảm giá đã hết lượt.', 'VOUCHER_USER_LIMIT' => 'Bạn đã hết lượt dùng mã này.', 'VOUCHER_WRONG_SHOP' => 'Mã không áp dụng cho các Shop đã chọn.', 'VOUCHER_MINIMUM_NOT_MET' => 'Đơn hàng chưa đạt giá trị tối thiểu.'];
            return ApiResponse::error($messages[$code] ?? 'Sản phẩm hiện không khả dụng.', $code, 422);
        }

        foreach ($orders as $order) {
            $notifications->create($order->user_id, null, 'order_created', 'order', $order->id, 'Đặt hàng thành công', "Đơn {$order->order_code} đã được tạo", ['status' => $order->status]);
            if ($order->shop?->owner_user_id) $notifications->create($order->shop->owner_user_id, $request->user(), $order->payment_method === 'cod' ? 'seller_cod_order_created' : 'seller_order_awaiting_payment', 'order', $order->id, 'Có đơn hàng mới', "Đơn {$order->order_code} vừa được đặt", ['status' => $order->status]);
        }
        $payload = (new OrderResource($orders[0]))->resolve($request);
        $payload['checkout_group_id'] = $group->id;
        $payload['checkout_orders'] = collect($orders)->map(fn ($order) => (new OrderResource($order))->resolve($request))->values();
        $payload['breakdown'] = $group->only(['subtotal', 'shipping_fee', 'discount_amount', 'total_amount', 'voucher_code']);
        return ApiResponse::success($payload, 'Đặt hàng thành công', 201);
    }

    public function index(Request $request): JsonResponse
    {
        $request->validate(['status' => ['nullable', 'in:pending,confirmed,processing,shipping,delivered,cancelled'], 'page' => ['nullable', 'integer', 'min:1']]);
        $query = $request->user()->orders()->with(['shop.owner', 'shipment'])->withSum('items', 'quantity')->latest();
        if ($status = $request->query('status')) $query->where('status', $status);
        $page = $query->paginate(20);
        return ApiResponse::success(OrderResource::collection($page->items())->resolve($request), meta: ['current_page' => $page->currentPage(), 'last_page' => $page->lastPage(), 'has_more' => $page->hasMorePages()]);
    }

    public function show(Request $request, Order $order): JsonResponse
    {
        $this->own($request, $order);
        return ApiResponse::success((new OrderResource($order->load(['shop.owner', 'items', 'payments', 'shipment'])))->resolve($request));
    }

    public function cancel(Request $request, Order $order, NotificationService $notifications, CommerceReservationService $reservations): JsonResponse
    {
        $this->own($request, $order);
        try {
            $order = DB::transaction(function () use ($order, $reservations): Order {
                $locked = Order::query()->lockForUpdate()->findOrFail($order->id);
                if (! in_array($locked->status, ['pending', 'confirmed'], true) || $locked->payment_status === 'paid') throw new \DomainException('ORDER_NOT_CANCELLABLE');
                if ($locked->checkout_group_id && $locked->checkoutGroup?->orders()->count() > 1) $reservations->releaseGroup($locked->checkoutGroup, 'Buyer cancelled checkout');
                else $reservations->releaseOrder($locked, 'Buyer cancelled');
                $locked->payments()->whereIn('status', ['pending', 'processing'])->update(['status' => 'cancelled', 'failed_at' => now()]);
                return $locked->fresh();
            }, 3);
        } catch (\DomainException) { return ApiResponse::error('Đơn hàng không thể hủy ở trạng thái hiện tại.', 'ORDER_NOT_CANCELLABLE', 422); }
        $order->load(['shop.owner', 'items', 'payments', 'shipment']);
        if ($order->shop?->owner_user_id) $notifications->create($order->shop->owner_user_id, $request->user(), 'buyer_order_cancelled', 'order', $order->id, 'Đơn hàng đã bị hủy', "Đơn {$order->order_code} đã được người mua hủy", ['status' => 'cancelled']);
        return ApiResponse::success((new OrderResource($order))->resolve($request));
    }

    private function own(Request $request, Order $order): void { abort_unless($order->user_id === $request->user()->id, 404); }
    private function orderCode(): string { do { $code = 'LUME-'.Str::upper(Str::random(8)); } while (Order::query()->where('order_code', $code)->exists()); return $code; }
}
