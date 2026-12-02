<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\PostResource;
use App\Models\Hashtag;
use App\Services\SocialVisibilityService;
use App\Support\ApiResponse;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

class HashtagController extends Controller
{
    public function __construct(private readonly SocialVisibilityService $visibility) {}

    public function show(Request $request, string $name): JsonResponse
    {
        $tag = $this->find($name);
        $count = $tag->posts()->whereIn('posts.id', $this->visibility->posts($request->user())->select('posts.id'))->count();

        return ApiResponse::success(['id' => $tag->id, 'name' => $tag->name, 'normalized_name' => $tag->normalized_name, 'post_count' => $count]);
    }

    public function posts(Request $request, string $name): JsonResponse
    {
        $validated = $request->validate(['sort' => ['nullable', 'in:top,recent'], 'cursor' => ['nullable', 'string', 'max:100'], 'limit' => ['nullable', 'integer', 'min:1', 'max:50']]);
        $tag = $this->find($name);
        $limit = (int) ($validated['limit'] ?? 20);
        $offset = $this->decodeCursor($validated['cursor'] ?? null);
        $query = $this->visibility->posts($request->user())->whereHas('hashtags', fn (Builder $hashtag) => $hashtag->whereKey($tag->id))
            ->with(['author', 'media', 'hashtags', 'mentions.mentionedUser', 'sharedPost.author', 'sharedPost.media'])->withCount(['likedBy', 'comments'])
            ->withExists(['likedBy as is_liked' => fn (Builder $q) => $q->where('users.id', $request->user()->id), 'savedBy as is_saved' => fn (Builder $q) => $q->where('users.id', $request->user()->id), 'shares as is_reposted' => fn (Builder $q) => $q->where('author_id', $request->user()->id)->where('post_type', 'repost')]);
        if (($validated['sort'] ?? 'top') === 'recent') {
            $query->latest();
        } else {
            $engagement = '(reposts_count * 5) + (SELECT COUNT(*) FROM post_likes WHERE post_likes.post_id = posts.id) * 3 + (SELECT COUNT(*) FROM comments WHERE comments.post_id = posts.id AND comments.deleted_at IS NULL) * 4';
            $query->orderByRaw($engagement.' DESC')->latest('posts.created_at');
        }
        $items = $query->offset($offset)->limit($limit + 1)->get();
        $hasMore = $items->count() > $limit;

        return ApiResponse::success(PostResource::collection($items->take($limit))->resolve($request), meta: ['next_cursor' => $hasMore ? $this->encodeCursor($offset + $limit) : null, 'has_more' => $hasMore]);
    }

    private function find(string $name): Hashtag
    {
        return Hashtag::query()->where('normalized_name', Str::lower(ltrim(urldecode($name), '#')))->firstOrFail();
    }

    private function decodeCursor(?string $cursor): int
    {
        $decoded = $cursor ? base64_decode(strtr($cursor, '-_', '+/'), true) : false;

        return is_string($decoded) && ctype_digit($decoded) ? (int) $decoded : 0;
    }

    private function encodeCursor(int $offset): string
    {
        return rtrim(strtr(base64_encode((string) $offset), '+/', '-_'), '=');
    }
}
