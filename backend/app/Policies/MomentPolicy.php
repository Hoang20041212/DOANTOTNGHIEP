<?php

namespace App\Policies;

use App\Models\Moment;
use App\Models\User;
use App\Services\SocialSafetyService;

class MomentPolicy
{
    public function view(User $user, Moment $moment): bool
    {
        if ($moment->expires_at->isPast()) return false;
        if ($moment->user_id === $user->id) return true;
        if (app(SocialSafetyService::class)->isBlockedBetween($user->id, $moment->user_id)) return false;
        if ($moment->visibility === 'public') return true;

        $followsOwner = $moment->user->followers()->whereKey($user->id)->exists();
        if ($moment->visibility === 'followers') return $followsOwner;
        if ($moment->visibility === 'friends') {
            return $followsOwner && $user->followers()->whereKey($moment->user_id)->exists();
        }

        return false;
    }

    public function update(User $user, Moment $moment): bool
    {
        return $user->id === $moment->user_id && $moment->expires_at->isFuture();
    }

    public function delete(User $user, Moment $moment): bool
    {
        return $user->id === $moment->user_id;
    }
}
