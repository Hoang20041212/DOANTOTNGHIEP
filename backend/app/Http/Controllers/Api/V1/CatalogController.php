<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\ProductResource;
use App\Http\Resources\ShopResource;
use App\Models\Product;
use App\Models\ProductCategory;
use App\Models\Shop;
use App\Services\SocialVisibilityService;
use App\Support\ApiResponse;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class CatalogController extends Controller
{
    public function __construct(private readonly SocialVisibilityService $visibility) {}

    public function categories(): JsonResponse
    {
        return ApiResponse::success(ProductCategory::query()->where('is_active', true)->orderBy('sort_order')->get(['id', 'name', 'slug', 'icon', 'sort_order']));
    }

    public function products(Request $request): JsonResponse
    {
        $request->validate(['q' => ['nullable', 'string', 'max:100'], 'category' => ['nullable', 'string', 'max:100'], 'shop' => ['nullable', 'string', 'max:100'], 'sort' => ['nullable', 'in:newest,popular,price_asc,price_desc'], 'cursor' => ['nullable', 'string']]);

        return $this->productPage($request);
    }

    public function shopProducts(Request $request, Shop $shop): JsonResponse
    {
        abort_unless($this->visibility->shops($request->user())->whereKey($shop->id)->exists(), 404);
        $request->merge(['shop' => $shop->id]);

        return $this->products($request);
    }

    public function product(Request $request, Product $product): JsonResponse
    {
        abort_unless($this->visibility->products($request->user())->whereKey($product->id)->exists(), 404);
        $this->loadProduct($product, $request->user()->id, true);

        return ApiResponse::success((new ProductResource($product))->resolve($request));
    }

    public function shop(Request $request, Shop $shop): JsonResponse
    {
        abort_unless($this->visibility->shops($request->user())->whereKey($shop->id)->exists(), 404);

        return ApiResponse::success((new ShopResource($shop->load('owner')))->resolve());
    }

    public function favorite(Request $request, Product $product): JsonResponse
    {
        abort_unless($product->status === 'active', 422, 'PRODUCT_UNAVAILABLE');
        $request->user()->favoriteProducts()->syncWithoutDetaching([$product->id => ['created_at' => now()]]);

        return ApiResponse::success(['product_id' => $product->id, 'is_favorite' => true]);
    }

    public function unfavorite(Request $request, Product $product): JsonResponse
    {
        $request->user()->favoriteProducts()->detach($product->id);

        return ApiResponse::success(['product_id' => $product->id, 'is_favorite' => false]);
    }

    private function productPage(Request $request): JsonResponse
    {
        $userId = $request->user()->id;
        $query = $this->visibility->products($request->user())
            ->with(['shop.owner', 'media'])
            ->withExists(['favoritedBy as is_favorite' => fn (Builder $query) => $query->where('users.id', $userId)]);
        if ($q = trim((string) $request->query('q', ''))) {
            $query->where(fn (Builder $builder) => $builder->where('name', 'like', "%{$q}%")->orWhere('description', 'like', "%{$q}%"));
        }
        if ($category = $request->query('category')) {
            $query->whereHas('category', fn (Builder $builder) => $builder->where('id', $category)->orWhere('slug', $category));
        }
        if ($shop = $request->query('shop')) {
            $query->where('shop_id', $shop);
        }
        match ($request->query('sort', 'newest')) {
            'popular' => $query->orderByDesc('sold_count')->orderByDesc('id'),
            'price_asc' => $query->orderBy('price')->orderBy('id'),
            'price_desc' => $query->orderByDesc('price')->orderByDesc('id'),
            default => $query->orderByDesc('created_at')->orderByDesc('id'),
        };
        $page = $query->cursorPaginate(20)->withQueryString();

        return ApiResponse::success(ProductResource::collection($page->items())->resolve($request), meta: ['next_cursor' => $page->nextCursor()?->encode(), 'has_more' => $page->hasMorePages()]);
    }

    private function loadProduct(Product $product, string $userId, bool $detail): void
    {
        $product->load($detail ? ['shop.owner', 'media', 'category'] : ['shop.owner', 'media']);
        $product->is_favorite = $product->favoritedBy()->where('users.id', $userId)->exists();
    }
}
