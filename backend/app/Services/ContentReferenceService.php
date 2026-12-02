<?php

namespace App\Services;

use App\Models\Comment;
use App\Models\Hashtag;
use App\Models\Mention;
use App\Models\Post;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

final class ContentReferenceService
{
    public const MAX_HASHTAGS = 20;

    public const MAX_MENTIONS = 10;

    public function __construct(
        private readonly SocialVisibilityService $visibility,
        private readonly NotificationService $notifications,
    ) {}

    public function syncPost(Post $post, User $actor): void
    {
        $content = (string) $post->content;
        $hashtags = $this->hashtags($content);
        $mentions = $this->mentionUsernames($content);
        $this->assertLimits($hashtags, $mentions);

        $hashtagIds = [];
        foreach ($hashtags as $normalized => $display) {
            $hashtag = Hashtag::firstOrCreate(['normalized_name' => $normalized], ['name' => $display]);
            $hashtagIds[$hashtag->id] = ['created_at' => now()];
        }
        $post->hashtags()->sync($hashtagIds);
        $this->syncMentions('post', $post->id, $mentions, $actor, $post);
    }

    public function syncComment(Comment $comment, User $actor, Post $post): void
    {
        $mentions = $this->mentionUsernames((string) $comment->content);
        $this->assertLimits([], $mentions);
        $this->syncMentions('comment', $comment->id, $mentions, $actor, $post);
    }

    /** @return array<string, string> normalized => display */
    public function hashtags(string $content): array
    {
        preg_match_all('/(?<![\p{L}\p{N}_])#([\p{L}\p{N}_]{1,50})/u', $content, $matches);
        $result = [];
        foreach ($matches[1] ?? [] as $name) {
            $normalized = Str::lower($name);
            $result[$normalized] ??= $name;
        }

        return $result;
    }

    /** @return array<string, string> normalized => text username */
    public function mentionUsernames(string $content): array
    {
        preg_match_all('/(?<![\p{L}\p{N}_.])@([A-Za-z0-9_.]{1,30})/u', $content, $matches);
        $result = [];
        foreach ($matches[1] ?? [] as $username) {
            $result[Str::lower($username)] ??= $username;
        }

        return $result;
    }

    private function assertLimits(array $hashtags, array $mentions): void
    {
        $errors = [];
        if (count($hashtags) > self::MAX_HASHTAGS) {
            $errors['content'][] = 'Một bài viết chỉ được chứa tối đa '.self::MAX_HASHTAGS.' hashtag.';
        }
        if (count($mentions) > self::MAX_MENTIONS) {
            $errors['content'][] = 'Nội dung chỉ được nhắc tối đa '.self::MAX_MENTIONS.' người.';
        }
        if ($errors !== []) {
            throw ValidationException::withMessages($errors);
        }
    }

    private function syncMentions(string $sourceType, string $sourceId, array $usernames, User $actor, Post $post): void
    {
        $existing = Mention::query()->where(['source_type' => $sourceType, 'source_id' => $sourceId])->pluck('mentioned_user_id')->all();
        $users = $usernames === [] ? collect() : $this->visibility->users($actor)
            ->whereIn(DB::raw('LOWER(username)'), array_keys($usernames))->get();
        $validIds = $users->filter(fn (User $user) => $this->visibility->canViewPost($user, $post))->pluck('id')->all();

        Mention::query()->where(['source_type' => $sourceType, 'source_id' => $sourceId])->whereNotIn('mentioned_user_id', $validIds)->delete();
        foreach ($users as $user) {
            if (! in_array($user->id, $validIds, true)) {
                continue;
            }
            $mention = Mention::firstOrCreate(['source_type' => $sourceType, 'source_id' => $sourceId, 'mentioned_user_id' => $user->id]);
            if (! $mention->wasRecentlyCreated || in_array($user->id, $existing, true)) {
                continue;
            }
            $type = $sourceType === 'post' ? 'post_mention' : 'comment_mention';
            $this->notifications->create(
                $user,
                $actor,
                $type,
                'post',
                $post->id,
                'Bạn được nhắc đến',
                "{$actor->display_name} đã nhắc đến bạn trong ".($sourceType === 'post' ? 'một bài viết' : 'một bình luận'),
                ['source_type' => $sourceType, 'source_id' => $sourceId],
                dedupe: true,
            );
        }
    }
}
