<?php

namespace App\Services;

use App\Http\Resources\PostResource;
use App\Http\Resources\ProductResource;
use App\Http\Resources\ShopResource;
use App\Http\Resources\UserSummaryResource;
use App\Models\Hashtag;
use App\Models\Post;
use App\Models\Product;
use App\Models\User;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\Request;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

final class ExploreService
{
    private const CATEGORY_KEYWORDS = [
        'technology' => ['công nghệ', 'cong nghe', 'tech', 'lập trình', 'lap trinh'],
        'travel' => ['du lịch', 'du lich', 'đà lạt', 'da lat', 'travel'],
        'photography' => ['nhiếp ảnh', 'nhiep anh', 'photo', 'camera'],
        'entertainment' => ['giải trí', 'giai tri', 'music', 'phim'],
        'lifestyle' => ['đời sống', 'doi song', 'lifestyle', 'ẩm thực', 'am thuc'],
    ];

    public function __construct(private readonly SocialVisibilityService $visibility) {}

    /** Deterministic Explore Ranking v2. No AI/ML is used. */
    public function explore(Request $request, ?string $category, int $limit, int $offset): array
    {
        $viewer = $request->user();
        $following = $viewer->following()->pluck('users.id')->all();
        $posts = $category === 'shop' ? collect() : $this->postCandidates($viewer, $category);
        $products = $category === 'video' ? collect() : $this->productCandidates($viewer, $category);
        $items = $posts->map(fn (Post $post) => $this->postItem($post, in_array($post->author_id, $following, true)))
            ->concat($products->map(fn (Product $product) => $this->productItem($product)))
            ->sortByDesc('score')->values();
        if (($category ?? 'for_you') === 'for_you') {
            $items = $this->diverse($this->interleaveForYou($items));
        }
        $page = $items->slice($offset, $limit)->values();

        return ['content' => $page->map(fn (array $item) => collect($item)->except(['score', 'author_id'])->all())->all(), 'next_cursor' => $offset + $limit < $items->count() ? $this->encodeCursor($offset + $limit) : null, 'has_more' => $offset + $limit < $items->count()];
    }

    public function suggestedCreators(Request $request, int $limit = 8): array
    {
        $viewer = $request->user();
        $following = $viewer->following()->pluck('users.id');
        $dismissed = DB::table('suggestion_dismissals')->where('user_id', $viewer->id)->where('expires_at', '>', now())->pluck('dismissed_user_id');
        $users = $this->visibility->users($viewer)->whereKeyNot($viewer->id)->whereNotIn('id', $following)->whereNotIn('id', $dismissed)
            ->withCount(['posts' => fn (Builder $q) => $q->whereNull('removed_at')->where('visibility', 'public')->where('created_at', '>=', now()->subDays(30)), 'followers', 'followers as mutual_count' => fn (Builder $q) => $q->whereIn('users.id', $following)])
            ->orderByDesc('mutual_count')->orderByDesc('is_verified')->orderByDesc('posts_count')->orderByDesc('followers_count')->orderByDesc('last_active_at')->limit($limit)->get();
        $users->each->setAttribute('is_following', false);

        return UserSummaryResource::collection($users)->resolve($request);
    }

    public function dismissSuggestion(User $viewer, User $candidate): void
    {
        DB::table('suggestion_dismissals')->updateOrInsert(['user_id' => $viewer->id, 'dismissed_user_id' => $candidate->id], ['expires_at' => now()->addDays(30), 'created_at' => now(), 'updated_at' => now()]);
    }

    public function trending(Request $request, int $limit = 10): array
    {
        $posts = $this->visibility->posts($request->user())->where('created_at', '>=', now()->subDays(7))->with('hashtags')->withCount(['likedBy', 'comments', 'shares'])->latest()->limit(500)->get();
        $topics = [];
        $caps = [];
        foreach ($posts as $post) {
            $tags = $post->hashtags;
            if ($tags->isEmpty() && $post->content) {
                preg_match_all('/(?<![\p{L}\p{N}_])#([\p{L}\p{N}_]{1,50})/u', $post->content, $matches);
                $tags = collect($matches[1] ?? [])->unique(fn (string $tag) => Str::lower($tag))->map(fn (string $tag) => (object) ['id' => 'runtime:'.Str::lower($tag), 'name' => $tag, 'normalized_name' => Str::lower($tag)]);
            }
            foreach ($tags as $tag) {
                $capKey = $tag->id.':'.$post->author_id;
                if (($caps[$capKey] ?? 0) >= 3) {
                    continue;
                }
                $caps[$capKey] = ($caps[$capKey] ?? 0) + 1;
                $hours = max(0, now()->diffInHours($post->created_at, true));
                $topics[$tag->id] ??= ['id' => $tag->id, 'key' => $tag->normalized_name, 'title' => '#'.$tag->name, 'slug' => $tag->normalized_name, 'post_count' => 0, 'authors' => [], 'score' => 0.0];
                $topics[$tag->id]['post_count']++;
                $topics[$tag->id]['authors'][$post->author_id] = true;
                $topics[$tag->id]['score'] += max(.15, 1 - ($hours / 168)) + min((int) $post->liked_by_count, 100) * .15 + min((int) $post->comments_count, 50) * .35 + min((int) $post->shares_count, 30) * .5;
            }
        }

        return collect($topics)->map(function (array $topic): array {
            $topic['unique_authors'] = count($topic['authors']);
            unset($topic['authors']);
            $topic['score'] = round($topic['score'], 2);

            return $topic;
        })->sortBy([['score', 'desc'], ['post_count', 'desc'], ['key', 'asc']])->take($limit)->values()->all();
    }

    public function search(Request $request, string $query, string $type, int $limit): array
    {
        $offset = $this->decodeCursor($request->query('cursor'));
        if ($type === 'all') {
            $users = $this->searchUsers($request, $query, 4, 0);
            $posts = $this->searchPosts($request, $query, 6, 0);
            $hashtags = $this->searchHashtags($request, $query, 6, 0);
            $products = $this->searchProducts($request, $query, 5, 0);
            $shops = $this->searchShops($request, $query, 4, 0);

            return ['data' => ['users' => array_slice($users, 0, 3), 'posts' => array_slice($posts, 0, 5), 'hashtags' => array_slice($hashtags, 0, 5), 'products' => array_slice($products, 0, 4), 'shops' => array_slice($shops, 0, 3), 'has_more' => ['users' => count($users) > 3, 'posts' => count($posts) > 5, 'hashtags' => count($hashtags) > 5, 'products' => count($products) > 4, 'shops' => count($shops) > 3]], 'meta' => null];
        }
        $items = match ($type) {
            'users' => $this->searchUsers($request, $query, $limit + 1, $offset),
            'posts' => $this->searchPosts($request, $query, $limit + 1, $offset),
            'products' => $this->searchProducts($request, $query, $limit + 1, $offset),
            'shops' => $this->searchShops($request, $query, $limit + 1, $offset),
            'hashtags' => $this->searchHashtags($request, $query, $limit + 1, $offset),
        };
        $hasMore = count($items) > $limit;

        return ['data' => array_slice($items, 0, $limit), 'meta' => ['next_cursor' => $hasMore ? $this->encodeCursor($offset + $limit) : null, 'has_more' => $hasMore]];
    }

    public function mentionSuggestions(Request $request, string $query, int $limit = 10): array
    {
        $viewer = $request->user();
        $following = $viewer->following()->pluck('users.id');
        $users = $this->visibility->users($viewer)->whereKeyNot($viewer->id)
            ->where(fn (Builder $q) => $q->where('username', 'like', $query.'%')->orWhere('display_name', 'like', $query.'%'))
            ->withExists(['followers as is_following' => fn (Builder $q) => $q->where('users.id', $viewer->id)])
            ->withCount(['followers as mutual_count' => fn (Builder $q) => $q->whereIn('users.id', $following)])
            ->orderByDesc('is_following')->orderByDesc('mutual_count')->orderByRaw('CASE WHEN LOWER(username)=? THEN 0 ELSE 1 END', [Str::lower($query)])->orderBy('username')->limit($limit)->get();

        return UserSummaryResource::collection($users)->resolve($request);
    }

    public function decodeCursor(mixed $cursor): int
    {
        if (! is_string($cursor) || $cursor === '') {
            return 0;
        }
        $decoded = base64_decode(strtr($cursor, '-_', '+/'), true);

        return is_string($decoded) && ctype_digit($decoded) ? (int) $decoded : 0;
    }

    private function encodeCursor(int $offset): string
    {
        return rtrim(strtr(base64_encode((string) $offset), '+/', '-_'), '=');
    }

    private function presentPosts(Builder $query, string $viewerId): Builder
    {
        return $query->with(['author', 'media', 'hashtags', 'mentions.mentionedUser', 'sharedPost.author', 'sharedPost.media'])->withCount(['likedBy', 'comments'])
            ->withExists(['likedBy as is_liked' => fn (Builder $q) => $q->where('users.id', $viewerId), 'savedBy as is_saved' => fn (Builder $q) => $q->where('users.id', $viewerId), 'shares as is_reposted' => fn (Builder $q) => $q->where('author_id', $viewerId)->where('post_type', 'repost')]);
    }

    private function postCandidates(User $viewer, ?string $category): Collection
    {
        $query = $this->presentPosts($this->visibility->posts($viewer), $viewer->id)->latest()->limit(240);
        if ($category === 'video') {
            $query->whereHas('media', fn (Builder $q) => $q->where('type', 'video'));
        }
        if (isset(self::CATEGORY_KEYWORDS[$category])) {
            $this->applyKeywords($query, 'content', self::CATEGORY_KEYWORDS[$category]);
        }
        if ($category === 'trending') {
            $query->where('created_at', '>=', now()->subDays(7));
        }

        return $query->get();
    }

    private function productCandidates(User $viewer, ?string $category): Collection
    {
        $query = $this->visibility->products($viewer)->with(['shop.owner', 'media', 'category'])->withExists(['favoritedBy as is_favorite' => fn (Builder $q) => $q->where('users.id', $viewer->id)])->latest()->limit(120);
        if (isset(self::CATEGORY_KEYWORDS[$category])) {
            $keywords = self::CATEGORY_KEYWORDS[$category];
            $query->where(function (Builder $q) use ($keywords): void {
                $this->applyKeywords($q, 'name', $keywords, true);
                $q->orWhereHas('category', fn (Builder $category) => $this->applyKeywords($category, 'name', $keywords, true));
            });
        }

        return $query->get();
    }

    private function applyKeywords(Builder $query, string $column, array $keywords, bool $nested = false): void
    {
        $callback = function (Builder $q) use ($column, $keywords): void {
            foreach ($keywords as $index => $keyword) {
                $index === 0 ? $q->where($column, 'like', "%{$keyword}%") : $q->orWhere($column, 'like', "%{$keyword}%");
            }
        };
        $nested ? $callback($query) : $query->where($callback);
    }

    private function postItem(Post $post, bool $following): array
    {
        $media = $post->media->first();
        $hours = max(0, now()->diffInHours($post->created_at, true));

        return ['id' => $post->id, 'type' => $media?->type === 'video' ? 'video' : 'post', 'title' => Str::limit((string) $post->content, 80), 'caption' => $post->content, 'media' => $media ? ['url' => $media->url, 'thumbnail_url' => $media->thumbnail_url ?: $media->url, 'type' => $media->type] : null, 'creator' => (new UserSummaryResource($post->author))->resolve(), 'engagement' => ['like_count' => (int) $post->liked_by_count, 'comment_count' => (int) $post->comments_count, 'is_liked' => (bool) $post->is_liked, 'is_saved' => (bool) $post->is_saved], 'created_at' => $post->created_at?->toISOString(), 'score' => max(0, 96 - min($hours, 96)) + (int) $post->liked_by_count * 3 + (int) $post->comments_count * 5 + ($following ? 12 : 0), 'author_id' => $post->author_id];
    }

    private function productItem(Product $product): array
    {
        $resource = (new ProductResource($product))->resolve();

        return ['id' => $product->id, 'type' => 'product', 'title' => $product->name, 'caption' => $product->description, 'media' => $resource['thumbnail'] ? ['url' => $resource['thumbnail'], 'thumbnail_url' => $resource['thumbnail'], 'type' => 'image'] : null, 'creator' => (new UserSummaryResource($product->shop->owner))->resolve(), 'engagement' => ['sold_count' => (int) $product->sold_count, 'rating' => (float) $product->rating, 'is_favorite' => (bool) $product->is_favorite], 'product' => $resource, 'created_at' => $product->created_at?->toISOString(), 'score' => max(0, 48 - min(now()->diffInHours($product->created_at, true), 48)) + log(1 + (int) $product->sold_count) * 4 + (float) $product->rating * 2, 'author_id' => 'product:'.$product->shop_id];
    }

    private function interleaveForYou(Collection $ranked): Collection
    {
        $posts = $ranked->where('type', '!=', 'product')->values();
        $products = $ranked->where('type', 'product')->values();
        if ($posts->isEmpty() || $products->isEmpty()) {
            return $ranked;
        }
        $mixed = collect();
        while ($posts->isNotEmpty() || $products->isNotEmpty()) {
            $mixed = $mixed->concat($posts->splice(0, 3))->concat($products->splice(0, 1));
        }

        return $mixed->values();
    }

    private function diverse(Collection $items): Collection
    {
        $result = collect();
        $deferred = collect();
        foreach ($items as $item) {
            $last = $result->take(-2)->pluck('author_id');
            ($last->count() === 2 && $last->every(fn ($id) => $id === $item['author_id']) ? $deferred : $result)->push($item);
        }

        return $result->concat($deferred)->values();
    }

    private function searchUsers(Request $request, string $term, int $limit, int $offset): array
    {
        $viewer = $request->user();
        $following = $viewer->following()->pluck('users.id');
        $normalized = Str::lower($term);
        $users = $this->visibility->users($viewer)->whereKeyNot($viewer->id)->where(fn (Builder $q) => $q->where('display_name', 'like', "%{$term}%")->orWhere('username', 'like', "%{$term}%"))
            ->withExists(['followers as is_following' => fn (Builder $q) => $q->where('users.id', $viewer->id)])->withCount(['followers as mutual_count' => fn (Builder $q) => $q->whereIn('users.id', $following)])
            ->orderByRaw('CASE WHEN LOWER(username)=? THEN 0 WHEN LOWER(username) LIKE ? THEN 1 WHEN LOWER(display_name)=? THEN 2 WHEN LOWER(display_name) LIKE ? THEN 3 ELSE 4 END', [$normalized, $normalized.'%', $normalized, $normalized.'%'])
            ->orderByDesc('is_following')->orderByDesc('mutual_count')->orderByDesc('is_verified')->orderByDesc('last_active_at')->offset($offset)->limit($limit)->get();

        return UserSummaryResource::collection($users)->resolve($request);
    }

    private function searchPosts(Request $request, string $term, int $limit, int $offset): array
    {
        $viewer = $request->user();
        $tag = Str::lower(ltrim($term, '#'));
        $posts = $this->presentPosts($this->visibility->posts($viewer), $viewer->id)->where(function (Builder $q) use ($term, $tag): void {
            $q->where('content', 'like', "%{$term}%")->orWhereHas('hashtags', fn (Builder $h) => $h->where('normalized_name', 'like', "%{$tag}%"))->orWhereHas('author', fn (Builder $a) => $a->where('username', 'like', "%{$term}%")->orWhere('display_name', 'like', "%{$term}%"));
        })->latest()->offset($offset)->limit($limit)->get();

        return PostResource::collection($posts)->resolve($request);
    }

    private function searchProducts(Request $request, string $term, int $limit, int $offset): array
    {
        $viewer = $request->user();
        $products = $this->visibility->products($viewer)->where(function (Builder $q) use ($term): void {
            $q->where('name', 'like', "%{$term}%")->orWhere('description', 'like', "%{$term}%")->orWhereHas('category', fn (Builder $c) => $c->where('name', 'like', "%{$term}%"))->orWhereHas('shop', fn (Builder $s) => $s->where('name', 'like', "%{$term}%"));
        })->with(['shop.owner', 'media', 'category'])->withExists(['favoritedBy as is_favorite' => fn (Builder $q) => $q->where('users.id', $viewer->id)])->orderByDesc('sold_count')->orderByDesc('rating')->latest()->offset($offset)->limit($limit)->get();

        return ProductResource::collection($products)->resolve($request);
    }

    private function searchShops(Request $request, string $term, int $limit, int $offset): array
    {
        $shops = $this->visibility->shops($request->user())->where(fn (Builder $q) => $q->where('name', 'like', "%{$term}%")->orWhere('slug', 'like', "%{$term}%"))->with('owner')->withCount(['products' => fn (Builder $p) => $p->where('status', 'active')->whereNull('removed_at')])->orderByDesc('rating')->orderByDesc('products_count')->offset($offset)->limit($limit)->get();
        $items = ShopResource::collection($shops)->resolve($request);
        foreach ($items as $index => $item) {
            $items[$index]['product_count'] = (int) $shops[$index]->products_count;
        }

        return $items;
    }

    private function searchHashtags(Request $request, string $term, int $limit, int $offset): array
    {
        $normalized = Str::lower(ltrim($term, '#'));
        $visible = $this->visibility->posts($request->user())->select('posts.id');

        return Hashtag::query()->where('normalized_name', 'like', "%{$normalized}%")->whereHas('posts', fn (Builder $p) => $p->whereIn('posts.id', $visible))->withCount(['posts' => fn (Builder $p) => $p->whereIn('posts.id', $visible)])
            ->orderByRaw('CASE WHEN normalized_name=? THEN 0 WHEN normalized_name LIKE ? THEN 1 ELSE 2 END', [$normalized, $normalized.'%'])->orderByDesc('posts_count')->offset($offset)->limit($limit)->get()
            ->map(fn (Hashtag $tag) => ['id' => $tag->id, 'name' => $tag->name, 'normalized_name' => $tag->normalized_name, 'post_count' => (int) $tag->posts_count])->all();
    }
}
