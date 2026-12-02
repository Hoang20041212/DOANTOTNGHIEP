<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\StoreCommentRequest;
use App\Http\Requests\StorePostRequest;
use App\Http\Requests\UpdatePostRequest;
use App\Http\Resources\CommentResource;
use App\Http\Resources\PostResource;
use App\Models\Post;
use App\Models\PostMedia;
use App\Models\User;
use App\Services\ContentReferenceService;
use App\Services\NotificationService;
use App\Services\RepostService;
use App\Services\SocialVisibilityService;
use App\Support\ApiResponse;
use App\Support\CursorMeta;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

class PostController extends Controller
{
    public function __construct(
        private readonly SocialVisibilityService $visibility,
        private readonly ContentReferenceService $references,
        private readonly RepostService $reposts,
    ) {}

    public function userPosts(Request $request, User $user): JsonResponse
    {
        $viewer = $request->user();
        $isFollowing = ! $viewer->is($user)
            && $viewer->following()->whereKey($user->id)->exists();

        $query = $this->present($this->visibility->posts($viewer), $viewer->id)
            ->where('author_id', $user->id)
            ->when(! $viewer->is($user), function (Builder $query) use ($isFollowing): void {
                $query->whereIn('visibility', $isFollowing
                    ? ['public', 'followers']
                    : ['public']);
            })
            ->orderByDesc('created_at')
            ->orderByDesc('id');
        $paginator = $query->cursorPaginate(min(max((int) $request->integer('limit', 20), 1), 100));

        return ApiResponse::success(
            PostResource::collection(collect($paginator->items()))->resolve($request),
            meta: CursorMeta::from($paginator),
        );
    }

    public function feed(Request $request): JsonResponse
    {
        $user = $request->user();
        $query = $this->present($this->visibility->posts($user), $user->id)
            ->whereNotIn('id', DB::table('hidden_posts')->where('user_id', $user->id)->select('post_id'))->orderByDesc('created_at')->orderByDesc('id');
        $paginator = $query->cursorPaginate(min(max((int) $request->integer('limit', 20), 1), 100));

        return ApiResponse::success(PostResource::collection(collect($paginator->items()))->resolve($request), meta: CursorMeta::from($paginator));
    }

    public function store(StorePostRequest $request): JsonResponse
    {
        $mediaIds = $request->validated('media_ids', []);
        if ($mediaIds && PostMedia::query()->whereIn('id', $mediaIds)->where('user_id', $request->user()->id)->whereNull('post_id')->where('status', 'temporary')->count() !== count($mediaIds)) {
            return ApiResponse::error('Media không hợp lệ hoặc đã được sử dụng', 'VALIDATION_ERROR', 422, ['media_ids' => ['Media không hợp lệ hoặc đã được sử dụng.']]);
        }
        $post = DB::transaction(function () use ($request, $mediaIds): Post {
            $post = Post::create(['author_id' => $request->user()->id, 'content' => $request->validated('content'), 'visibility' => $request->validated('visibility'), 'post_type' => 'normal']);
            if ($mediaIds) {
                PostMedia::query()->whereIn('id', $mediaIds)->update(['post_id' => $post->id, 'status' => 'attached_post']);
            }

            $this->references->syncPost($post, $request->user());

            return $post;
        });

        return ApiResponse::success((new PostResource($this->findPresented($post, $request->user()->id)))->resolve($request), 'Tạo bài viết thành công', 201);
    }

    public function show(Request $request, Post $post): JsonResponse
    {
        if (Gate::denies('view', $post)) {
            return $this->forbidden();
        }

        return ApiResponse::success((new PostResource($this->findPresented($post, $request->user()->id)))->resolve($request));
    }

    public function update(UpdatePostRequest $request, Post $post): JsonResponse
    {
        if (Gate::denies('update', $post)) {
            return $this->forbidden();
        }
        $data = $request->validated();
        if (array_key_exists('content', $data) && $data['content'] !== $post->content) {
            $data['edited_at'] = now();
        }
        DB::transaction(function () use ($post, $data, $request): void {
            $post->update($data);
            if (array_key_exists('content', $data)) {
                $this->references->syncPost($post, $request->user());
            }
        });

        return ApiResponse::success((new PostResource($this->findPresented($post, $request->user()->id)))->resolve($request), 'Cập nhật bài viết thành công');
    }

    public function destroy(Request $request, Post $post): JsonResponse|Response
    {
        if (Gate::denies('delete', $post)) {
            return $this->forbidden();
        }
        DB::transaction(function () use ($post): void {
            if ($post->shared_post_id && in_array($post->post_type, ['repost', 'quote'], true)) {
                Post::query()->whereKey($post->shared_post_id)->where('reposts_count', '>', 0)->decrement('reposts_count');
            }
            $post->delete();
        });

        return response()->noContent();
    }

    public function like(Request $request, Post $post, NotificationService $notifications): JsonResponse
    {
        if (Gate::denies('view', $post)) {
            return $this->forbidden();
        }
        $changes = $post->likedBy()->syncWithoutDetaching([$request->user()->id => ['created_at' => now()]]);
        if ($changes['attached']) {
            $notifications->create($post->author_id, $request->user(), 'post_like', 'post', $post->id, 'Lượt thích mới', "{$request->user()->display_name} đã thích bài viết của bạn", dedupe: true);
        }

        return ApiResponse::success(['post_id' => $post->id, 'is_liked' => true, 'like_count' => $post->likedBy()->count()], 'Đã thích bài viết', 201);
    }

    public function unlike(Request $request, Post $post): Response|JsonResponse
    {
        if (Gate::denies('view', $post)) {
            return $this->forbidden();
        }
        $post->likedBy()->detach($request->user()->id);

        return response()->noContent();
    }

    public function save(Request $request, Post $post): JsonResponse
    {
        if (Gate::denies('view', $post)) {
            return $this->forbidden();
        }
        $post->savedBy()->syncWithoutDetaching([$request->user()->id => ['created_at' => now()]]);

        return ApiResponse::success(['post_id' => $post->id, 'is_saved' => true], 'Đã lưu bài viết', 201);
    }

    public function unsave(Request $request, Post $post): Response|JsonResponse
    {
        if (Gate::denies('view', $post)) {
            return $this->forbidden();
        }
        $post->savedBy()->detach($request->user()->id);

        return response()->noContent();
    }

    public function pin(Request $request, Post $post): JsonResponse
    {
        if (Gate::denies('update', $post)) {
            return $this->forbidden();
        }
        DB::transaction(function () use ($post): void {
            Post::query()->where('author_id', $post->author_id)->where('is_pinned', true)->whereKeyNot($post->id)->update(['is_pinned' => false, 'pinned_at' => null]);
            $post->update(['is_pinned' => true, 'pinned_at' => now()]);
        });

        return ApiResponse::success((new PostResource($this->findPresented($post, $request->user()->id)))->resolve($request), 'Đã ghim bài viết');
    }

    public function unpin(Request $request, Post $post): JsonResponse
    {
        if (Gate::denies('update', $post)) {
            return $this->forbidden();
        }
        $post->update(['is_pinned' => false, 'pinned_at' => null]);

        return ApiResponse::success((new PostResource($this->findPresented($post, $request->user()->id)))->resolve($request), 'Đã bỏ ghim bài viết');
    }

    public function hide(Request $request, Post $post): JsonResponse
    {
        if (Gate::denies('view', $post)) {
            return $this->forbidden();
        }
        if ($post->author_id === $request->user()->id) {
            return ApiResponse::error('Không thể ẩn bài viết của chính bạn', 'VALIDATION_ERROR', 422);
        }
        DB::table('hidden_posts')->insertOrIgnore(['user_id' => $request->user()->id, 'post_id' => $post->id, 'created_at' => now()]);

        return ApiResponse::success(['post_id' => $post->id, 'is_hidden' => true], 'Đã ẩn bài viết');
    }

    public function comments(Request $request, Post $post): JsonResponse
    {
        if (Gate::denies('view', $post)) {
            return $this->forbidden();
        }
        $paginator = $post->comments()->whereNull('parent_comment_id')->with(['user', 'mentions.mentionedUser'])->latest('id')->cursorPaginate(min(max((int) $request->integer('limit', 20), 1), 100));

        return ApiResponse::success(CommentResource::collection(collect($paginator->items()))->resolve($request), meta: CursorMeta::from($paginator));
    }

    public function comment(StoreCommentRequest $request, Post $post, NotificationService $notifications): JsonResponse
    {
        if (Gate::denies('view', $post)) {
            return $this->forbidden();
        }
        $comment = $post->comments()->create(['user_id' => $request->user()->id, 'content' => $request->validated('content'), 'parent_comment_id' => $request->validated('parent_comment_id')]);
        $this->references->syncComment($comment, $request->user(), $post);
        $parent = $comment->parent_comment_id ? $post->comments()->find($comment->parent_comment_id) : null;
        if ($parent) {
            $notifications->create($parent->user_id, $request->user(), 'comment_reply', 'post', $post->id, 'Phản hồi mới', "{$request->user()->display_name} đã trả lời bình luận của bạn", ['comment_id' => $comment->id]);
        }
        if (! $parent || $parent->user_id !== $post->author_id) {
            $notifications->create($post->author_id, $request->user(), 'post_comment', 'post', $post->id, 'Bình luận mới', "{$request->user()->display_name} đã bình luận bài viết của bạn", ['comment_id' => $comment->id]);
        }

        return ApiResponse::success((new CommentResource($comment->load(['user', 'mentions.mentionedUser'])))->resolve($request), 'Đã bình luận', 201);
    }

    private function present(Builder $query, string $userId): Builder
    {
        return $query->with(['author', 'media', 'hashtags', 'mentions.mentionedUser', 'sharedPost.author', 'sharedPost.media'])->withCount(['likedBy', 'comments'])
            ->withExists(['likedBy as is_liked' => fn (Builder $q) => $q->where('users.id', $userId)])
            ->withExists(['savedBy as is_saved' => fn (Builder $q) => $q->where('users.id', $userId)])
            ->withExists(['shares as is_reposted' => fn (Builder $q) => $q->where('author_id', $userId)->where('post_type', 'repost')]);
    }

    public function repost(Request $request, Post $post): JsonResponse
    {
        if (Gate::denies('view', $post)) {
            return $this->forbidden();
        }
        $repost = $this->reposts->repost($post, $request->user());

        return ApiResponse::success((new PostResource($this->findPresented($repost, $request->user()->id)))->resolve($request), 'Đã đăng lại bài viết', 201);
    }

    public function undoRepost(Request $request, Post $post): Response
    {
        $this->reposts->undo($post, $request->user());

        return response()->noContent();
    }

    public function quote(Request $request, Post $post): JsonResponse
    {
        if (Gate::denies('view', $post)) {
            return $this->forbidden();
        }
        $validated = $request->validate(['content' => ['required', 'string', 'max:5000'], 'visibility' => ['nullable', 'in:public,followers,private']]);
        $quote = $this->reposts->quote($post, $request->user(), $validated['content'], $validated['visibility'] ?? 'public');

        return ApiResponse::success((new PostResource($this->findPresented($quote, $request->user()->id)))->resolve($request), 'Đã trích dẫn bài viết', 201);
    }

    private function findPresented(Post $post, string $userId): Post
    {
        return $this->present(Post::query(), $userId)->findOrFail($post->id);
    }

    private function forbidden(): JsonResponse
    {
        return ApiResponse::error('Bạn không có quyền thực hiện thao tác này', 'FORBIDDEN', 403);
    }
}
