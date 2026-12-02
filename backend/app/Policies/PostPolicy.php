<?php

namespace App\Policies;

use App\Models\Post;
use App\Models\User;
use App\Services\SocialVisibilityService;

class PostPolicy
{
    public function __construct(private readonly SocialVisibilityService $visibility) {}

    public function view(?User $user, Post $post): bool
    {
        return $user
            ? $this->visibility->canViewPost($user, $post)
            : $post->visibility === 'public' && $post->removed_at === null && $post->author?->account_status === 'active';
    }

    public function update(User $user, Post $post): bool
    {
        return $user->id === $post->author_id;
    }

    public function delete(User $user, Post $post): bool
    {
        return $user->id === $post->author_id;
    }
}
