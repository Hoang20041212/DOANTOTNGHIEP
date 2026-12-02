<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Address;
use App\Models\CartItem;
use App\Models\Product;
use App\Services\ShippingService;
use App\Services\VoucherService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class CheckoutController extends Controller
{
    public function quote(Request $request, ShippingService $shipping, VoucherService $vouchers): JsonResponse
    {
        $data = $request->validate(['address_id' => ['required', 'ulid'], 'cart_item_ids' => ['required', 'array', 'min:1'], 'cart_item_ids.*' => ['ulid', 'distinct'], 'voucher_code' => ['nullable', 'string', 'max:60']]);
        $address = Address::query()->where('user_id', $request->user()->id)->find($data['address_id']);
        if (! $address) return ApiResponse::error('Địa chỉ không hợp lệ.', 'INVALID_ADDRESS', 422);
        $items = CartItem::query()->whereIn('id', $data['cart_item_ids'])->whereHas('cart', fn ($q) => $q->where('user_id', $request->user()->id))->get();
        if ($items->count() !== count($data['cart_item_ids'])) return ApiResponse::error('Giỏ hàng không hợp lệ.', 'INVALID_CART', 422);
        $products = Product::query()->whereIn('id', $items->pluck('product_id'))->with(['shop.owner'])->get()->keyBy('id'); $groups = [];
        foreach ($items as $item) { $product = $products->get($item->product_id); if (! $product || $product->status !== 'active' || $product->stock < $item->quantity || $product->shop?->status !== 'active' || $product->shop?->owner?->account_status !== 'active' || ! $product->shop?->owner?->is_verified) return ApiResponse::error('Sản phẩm không khả dụng.', 'PRODUCT_UNAVAILABLE', 422); $groups[$product->shop_id][] = [$item, $product]; }
        $subtotals = collect($groups)->map(fn ($pairs) => collect($pairs)->sum(fn ($pair) => $pair[1]->price * $pair[0]->quantity))->all();
        try { $discount = $vouchers->calculate($data['voucher_code'] ?? null, $request->user(), $subtotals); }
        catch (\DomainException $e) { return ApiResponse::error('Mã giảm giá không thể áp dụng.', $e->getMessage(), 422); }
        $options = $shipping->options($address, $groups);
        return ApiResponse::success(['subtotal' => array_sum($subtotals), 'discount_amount' => $discount['discount'], 'voucher_code' => $discount['code'], 'shipping_options' => collect($options)->map(fn ($option) => [...$option, 'total_amount' => array_sum($subtotals) + $option['total_fee'] - $discount['discount']])]);
    }
}
