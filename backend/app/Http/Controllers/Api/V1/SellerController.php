<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\ProductResource;
use App\Http\Resources\ShopResource;
use App\Models\PostMedia;
use App\Models\Product;
use App\Models\Shop;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

class SellerController extends Controller
{
    public function myShop(Request $request): JsonResponse
    {
        $shop = Shop::withTrashed()->where('owner_user_id', $request->user()->id)->with('owner')->first();

        return $shop
            ? ApiResponse::success((new ShopResource($shop))->resolve($request))
            : ApiResponse::error('Bạn chưa có gian hàng.', 'SHOP_NOT_FOUND', 404);
    }

    public function userShop(Request $request, string $user): JsonResponse
    {
        $shop = Shop::query()->where('owner_user_id', $user)->where('status', 'active')->with('owner')->firstOrFail();

        return ApiResponse::success((new ShopResource($shop))->resolve($request));
    }

    public function storeShop(Request $request): JsonResponse
    {
        if ($response = $this->verifiedGate($request)) return $response;
        if (Shop::withTrashed()->where('owner_user_id', $request->user()->id)->exists()) {
            return ApiResponse::error('Tài khoản đã có gian hàng.', 'SHOP_ALREADY_EXISTS', 409);
        }
        $data = $this->shopData($request);
        $shop = Shop::create([
            ...$data,
            'owner_user_id' => $request->user()->id,
            'slug' => $this->uniqueSlug($data['name']),
            'status' => 'active',
        ])->load('owner');

        return ApiResponse::success((new ShopResource($shop))->resolve($request), 'Tạo gian hàng thành công', 201);
    }

    public function updateShop(Request $request, Shop $shop): JsonResponse
    {
        $this->ownsShop($request, $shop);
        $data = $this->shopData($request, true);
        if (isset($data['name']) && $data['name'] !== $shop->name) {
            $data['slug'] = $this->uniqueSlug($data['name'], $shop->id);
        }
        $shop->update($data);

        return ApiResponse::success((new ShopResource($shop->fresh('owner')))->resolve($request));
    }

    public function sellerProducts(Request $request): JsonResponse
    {
        $shop = Shop::withTrashed()->where('owner_user_id', $request->user()->id)->firstOrFail();
        $products = Product::withTrashed()->where('shop_id', $shop->id)->with(['shop.owner', 'media', 'category'])->latest()->paginate(20);

        return ApiResponse::success(ProductResource::collection($products->items())->resolve($request), meta: [
            'current_page' => $products->currentPage(), 'last_page' => $products->lastPage(), 'has_more' => $products->hasMorePages(),
        ]);
    }

    public function storeProduct(Request $request): JsonResponse
    {
        if ($response = $this->verifiedGate($request)) return $response;
        $shop = Shop::query()->where('owner_user_id', $request->user()->id)->first();
        if (! $shop || $shop->status !== 'active') {
            return ApiResponse::error('Gian hàng phải đang hoạt động.', 'ACTIVE_SHOP_REQUIRED', 403);
        }
        $data = $this->productData($request);
        $product = DB::transaction(function () use ($request, $shop, $data): Product {
            $mediaIds = $data['media_ids'] ?? [];
            unset($data['media_ids'], $data['primary_media_id']);
            $product = Product::create([...$data, 'shop_id' => $shop->id, 'slug' => $this->uniqueProductSlug($data['name'])]);
            $this->syncMedia($request, $product, $mediaIds, $request->input('primary_media_id'));
            return $product;
        });

        return ApiResponse::success((new ProductResource($product->load(['shop.owner', 'media', 'category'])))->resolve($request), 'Tạo sản phẩm thành công', 201);
    }

    public function updateProduct(Request $request, Product $product): JsonResponse
    {
        if ($response = $this->verifiedGate($request)) return $response;
        $this->ownsProduct($request, $product);
        if ($product->shop->status !== 'active') {
            return ApiResponse::error('Gian hàng phải đang hoạt động.', 'ACTIVE_SHOP_REQUIRED', 403);
        }
        $data = $this->productData($request, true);
        DB::transaction(function () use ($request, $product, $data): void {
            $mediaIds = $data['media_ids'] ?? null;
            unset($data['media_ids'], $data['primary_media_id']);
            if (isset($data['name']) && $data['name'] !== $product->name) {
                $data['slug'] = $this->uniqueProductSlug($data['name'], $product->id);
            }
            $product->update($data);
            if ($mediaIds !== null) $this->syncMedia($request, $product, $mediaIds, $request->input('primary_media_id'));
        });

        return ApiResponse::success((new ProductResource($product->fresh()->load(['shop.owner', 'media', 'category'])))->resolve($request));
    }

    public function destroyProduct(Request $request, Product $product): JsonResponse
    {
        $this->ownsProduct($request, $product);
        $product->update(['status' => 'archived']);
        $product->delete();

        return ApiResponse::success(null, 'Đã lưu trữ sản phẩm');
    }

    private function verifiedGate(Request $request): ?JsonResponse
    {
        return $request->user()->is_verified ? null : ApiResponse::error(
            'Tài khoản phải được xác minh để bán hàng.', 'VERIFIED_ACCOUNT_REQUIRED', 403
        );
    }

    private function shopData(Request $request, bool $partial = false): array
    {
        $required = $partial ? 'sometimes' : 'required';
        return $request->validate([
            'name' => [$required, 'string', 'min:2', 'max:120'],
            'logo_url' => ['sometimes', 'nullable', 'url:http,https', 'max:2048'],
            'cover_url' => ['sometimes', 'nullable', 'url:http,https', 'max:2048'],
            'description' => ['sometimes', 'nullable', 'string', 'max:2000'],
            'phone' => ['sometimes', 'nullable', 'string', 'max:20'],
            'address' => ['sometimes', 'nullable', 'string', 'max:255'],
            'status' => ['sometimes', Rule::in(['active', 'suspended', 'disabled'])],
        ]);
    }

    private function productData(Request $request, bool $partial = false): array
    {
        $required = $partial ? 'sometimes' : 'required';
        return $request->validate([
            'category_id' => [$required, 'ulid', 'exists:product_categories,id'],
            'name' => [$required, 'string', 'min:2', 'max:180'],
            'description' => ['sometimes', 'nullable', 'string', 'max:10000'],
            'price' => [$required, 'integer', 'min:1'],
            'original_price' => ['sometimes', 'nullable', 'integer', 'min:1'],
            'stock' => [$required, 'integer', 'min:0'],
            'status' => ['sometimes', Rule::in(['draft', 'active', 'inactive', 'archived'])],
            'media_ids' => ['sometimes', 'array', 'max:10'],
            'media_ids.*' => ['ulid', 'distinct', 'exists:post_media,id'],
            'primary_media_id' => ['sometimes', 'nullable', 'ulid'],
        ]);
    }

    private function syncMedia(Request $request, Product $product, array $mediaIds, ?string $primary): void
    {
        if ($primary && ! in_array($primary, $mediaIds, true)) {
            abort(422, 'PRIMARY_MEDIA_MUST_BE_ATTACHED');
        }
        $owned = PostMedia::query()->where('user_id', $request->user()->id)->whereIn('id', $mediaIds)->get();
        abort_unless($owned->count() === count($mediaIds), 422, 'INVALID_PRODUCT_MEDIA');
        $ordered = collect($mediaIds)->sortBy(fn (string $id) => $id === $primary ? 0 : 1)->values();
        $detached = DB::table('product_media')->where('product_id', $product->id)->pluck('media_id')->diff($ordered);
        DB::table('product_media')->where('product_id', $product->id)->delete();
        if ($ordered->isNotEmpty()) {
            $now = now();
            DB::table('product_media')->insert($ordered->map(fn (string $id, int $index) => [
                'id' => (string) Str::ulid(),
                'product_id' => $product->id,
                'media_id' => $id,
                'sort_order' => $index,
                'created_at' => $now,
                'updated_at' => $now,
            ])->all());
        }
        PostMedia::query()->whereIn('id', $detached)->update(['status' => 'temporary']);
        PostMedia::query()->whereIn('id', $mediaIds)->update(['status' => 'attached_product']);
    }

    private function ownsShop(Request $request, Shop $shop): void
    {
        abort_unless($shop->owner_user_id === $request->user()->id, 404);
    }

    private function ownsProduct(Request $request, Product $product): void
    {
        abort_unless($product->shop()->where('owner_user_id', $request->user()->id)->exists(), 404);
    }

    private function uniqueSlug(string $name, ?string $ignore = null): string
    {
        $base = Str::slug($name) ?: 'shop'; $slug = $base; $i = 2;
        while (Shop::withTrashed()->where('slug', $slug)->when($ignore, fn ($q) => $q->where('id', '!=', $ignore))->exists()) $slug = $base.'-'.$i++;
        return $slug;
    }

    private function uniqueProductSlug(string $name, ?string $ignore = null): string
    {
        $base = Str::slug($name) ?: 'product'; $slug = $base; $i = 2;
        while (Product::withTrashed()->where('slug', $slug)->when($ignore, fn ($q) => $q->where('id', '!=', $ignore))->exists()) $slug = $base.'-'.$i++;
        return $slug;
    }
}
