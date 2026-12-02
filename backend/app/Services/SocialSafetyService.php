<?php

namespace App\Services;

use App\Models\User;
use Illuminate\Support\Facades\DB;

final class SocialSafetyService
{
    public function isBlockedBetween(string $firstId, string $secondId): bool
    {
        return DB::table('blocked_users')->where(fn ($q) => $q->where(['blocker_id' => $firstId, 'blocked_id' => $secondId])->orWhere(['blocker_id' => $secondId, 'blocked_id' => $firstId]))->exists();
    }
    public function mayMessage(User $sender, User $recipient): bool
    {
        if ($sender->is($recipient) || $this->isBlockedBetween($sender->id, $recipient->id)) return false;
        return match ($recipient->message_privacy) {
            'nobody' => false,
            'following' => $recipient->following()->whereKey($sender->id)->exists(),
            default => true,
        };
    }
}
