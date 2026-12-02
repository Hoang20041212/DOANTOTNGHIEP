<?php

namespace App\Services;

use App\Models\Post;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

final class RepostService
{
    public function __construct(
        private readonly NotificationService $notifications,
        private readonly ContentReferenceService $references,
    ) {}

    public function repost(Post $original, User $actor): Post
    {
        if ($original->post_type === 'repost' && $original->sharedPost) {
            $original = $original->sharedPost;
        }
        $key = hash('sha256', $actor->id.':'.$original->id);

        return DB::transaction(function () use ($original, $actor, $key): Post {
            $locked = Post::query()->lockForUpdate()->findOrFail($original->id);
            $repost = Post::withTrashed()->where('repost_key', $key)->first();
            if ($repost?->trashed()) {
                $repost->restore();
            } elseif (! $repost) {
                $repost = Post::create([
                    'author_id' => $actor->id,
                    'content' => null,
                    'visibility' => 'public',
                    'shared_post_id' => $locked->id,
                    'post_type' => 'repost',
                    'repost_key' => $key,
                ]);
                $locked->increment('reposts_count');
                $this->notifications->create($locked->author_id, $actor, 'post_repost', 'post', $locked->id, 'Lượt đăng lại mới', "{$actor->display_name} đã đăng lại bài viết của bạn", dedupe: true);
            }

            return $repost->fresh();
        });
    }

    public function undo(Post $original, User $actor): bool
    {
        $key = hash('sha256', $actor->id.':'.$original->id);

        return DB::transaction(function () use ($original, $key): bool {
            $repost = Post::query()->where('repost_key', $key)->where('post_type', 'repost')->lockForUpdate()->first();
            if (! $repost) {
                return false;
            }
            $repost->forceDelete();
            Post::query()->whereKey($original->id)->where('reposts_count', '>', 0)->decrement('reposts_count');

            return true;
        });
    }

    public function quote(Post $original, User $actor, string $content, string $visibility): Post
    {
        if (trim($content) === '') {
            throw ValidationException::withMessages(['content' => ['Nội dung trích dẫn là bắt buộc.']]);
        }

        return DB::transaction(function () use ($original, $actor, $content, $visibility): Post {
            $locked = Post::query()->lockForUpdate()->findOrFail($original->id);
            $quote = Post::create([
                'author_id' => $actor->id,
                'content' => $content,
                'visibility' => $visibility,
                'shared_post_id' => $locked->id,
                'post_type' => 'quote',
            ]);
            $this->references->syncPost($quote, $actor);
            $locked->increment('reposts_count');
            $this->notifications->create($locked->author_id, $actor, 'post_quote', 'post', $locked->id, 'Lượt trích dẫn mới', "{$actor->display_name} đã trích dẫn bài viết của bạn", ['quote_post_id' => $quote->id], dedupe: true);

            return $quote;
        });
    }
}
