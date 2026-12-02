<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\PostResource;
use App\Models\Comment;
use App\Models\Post;
use App\Support\ApiResponse;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ActivityController extends Controller
{
    public function likedPosts(Request $request): JsonResponse
    {
        return $this->postActivity($request, 'post_likes', 'liked');
    }

    public function savedPosts(Request $request): JsonResponse
    {
        return $this->postActivity($request, 'saved_posts', 'saved');
    }

    public function comments(Request $request): JsonResponse
    {
        $page = Comment::query()->where('user_id', $request->user()->id)->with(['post.author', 'post.media'])
            ->latest()->paginate(min(max($request->integer('limit', 20), 1), 100));
        $items = collect($page->items())->map(fn (Comment $comment) => [
            'id' => $comment->id, 'type' => 'commented', 'preview' => $comment->content,
            'post_id' => $comment->post_id, 'post_available' => (bool) $comment->post,
            'created_at' => $comment->created_at?->toISOString(),
        ]);

        return ApiResponse::success($items, meta: $this->meta($page));
    }

    private function postActivity(Request $request, string $table, string $type): JsonResponse
    {
        $page = Post::query()->whereIn('id', fn ($query) => $query->from($table)->select('post_id')->where('user_id', $request->user()->id))
            ->with(['author', 'media'])->withCount(['likedBy', 'comments'])
            ->withExists(['likedBy as is_liked' => fn (Builder $query) => $query->where('users.id', $request->user()->id)])
            ->withExists(['savedBy as is_saved' => fn (Builder $query) => $query->where('users.id', $request->user()->id)])
            ->orderByDesc(fn ($query) => $query->from($table)->select('created_at')->whereColumn('post_id', 'posts.id')->where('user_id', $request->user()->id)->limit(1))
            ->paginate(min(max($request->integer('limit', 20), 1), 100));
        $items = collect($page->items())->map(fn (Post $post) => [
            'id' => "{$type}:{$post->id}", 'type' => $type, 'post' => (new PostResource($post))->resolve($request),
        ]);

        return ApiResponse::success($items, meta: $this->meta($page));
    }

    private function meta($page): array
    {
        return ['current_page' => $page->currentPage(), 'last_page' => $page->lastPage(), 'has_more' => $page->hasMorePages()];
    }
}
