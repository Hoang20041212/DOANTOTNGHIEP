<?php

use App\Models\Conversation;
use Illuminate\Support\Facades\Broadcast;

Broadcast::channel('conversation.{conversationId}', function ($user, string $conversationId): bool {
    return Conversation::query()->whereKey($conversationId)->whereHas('members', fn ($query) => $query->where('users.id', $user->id))->exists();
});

Broadcast::channel('chat.presence', function ($user): array {
    return ['id' => $user->id, 'display_name' => $user->display_name, 'avatar_url' => $user->avatar_url];
});

Broadcast::channel('user.{userId}', fn ($user, string $userId): bool => $user->id === $userId);
