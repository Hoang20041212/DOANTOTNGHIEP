<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\ProductResource;
use App\Models\Cart;
use App\Models\CartItem;
use App\Models\Product;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class CartController extends Controller
{
    public function show(Request $request): JsonResponse
    {
        return ApiResponse::success($this->payload($request));
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate(['product_id' => ['required', 'ulid', 'exists:products,id'], 'quantity' => ['required', 'integer', 'min:1']]);
        $product = Product::query()->findOrFail($data['product_id']);
        $product->load('shop.owner');
        if (! $this->available($product)) {
            return ApiResponse::error('Sản phẩm hiện không khả dụng.', 'PRODUCT_UNAVAILABLE', 422);
        }
        $cart = Cart::query()->firstOrCreate(['user_id' => $request->user()->id]);
        $item = $cart->items()->firstOrNew(['product_id' => $product->id]);
        $quantity = (int) ($item->exists ? $item->quantity : 0) + (int) $data['quantity'];
        if ($quantity > $product->stock) {
            return ApiResponse::error("Sản phẩm chỉ còn {$product->stock} sản phẩm trong kho.", 'OUT_OF_STOCK', 422);
        }
        $item->quantity = $quantity;
        $item->save();

        return ApiResponse::success($this->payload($request), status: 201);
    }

    public function update(Request $request, CartItem $item): JsonResponse
    {
        $this->own($request, $item);
        $data = $request->validate(['quantity' => ['required', 'integer', 'min:1']]);
        $product = $item->product;
        $product->loadMissing('shop.owner');
        if (! $this->available($product)) {
            return ApiResponse::error('Sản phẩm hiện không khả dụng.', 'PRODUCT_UNAVAILABLE', 422);
        }
        if ($data['quantity'] > $product->stock) {
            return ApiResponse::error("Sản phẩm chỉ còn {$product->stock} sản phẩm trong kho.", 'OUT_OF_STOCK', 422);
        }
        $item->update(['quantity' => $data['quantity']]);

        return ApiResponse::success($this->payload($request));
    }

    public function destroy(Request $request, CartItem $item): JsonResponse
    {
        $this->own($request, $item);
        $item->delete();

        return ApiResponse::success($this->payload($request));
    }

    private function own(Request $request, CartItem $item): void
    {
        abort_unless($item->cart()->where('user_id', $request->user()->id)->exists(), 404);
    }

    private function payload(Request $request): array
    {
        $cart = Cart::query()->firstOrCreate(['user_id' => $request->user()->id]);
        $cart->load(['items.product.shop.owner', 'items.product.media']);
        $items = $cart->items->map(fn (CartItem $item) => [
            'id' => $item->id,
            'quantity' => (int) $item->quantity,
            'line_total' => (int) $item->product->price * $item->quantity,
            'is_available' => $this->available($item->product) && $item->quantity <= $item->product->stock,
            'product' => (new ProductResource($item->product))->resolve($request),
        ])->values();

        return ['id' => $cart->id, 'items' => $items, 'item_count' => $cart->items->sum('quantity'), 'subtotal' => $cart->items->sum(fn ($item) => $item->product->price * $item->quantity)];
    }

    private function available(Product $product): bool
    {
        return ! $product->trashed()
            && $product->status === 'active'
            && $product->shop?->status === 'active'
            && $product->shop?->owner?->account_status === 'active'
            && (bool) $product->shop?->owner?->is_verified;
    }
}
