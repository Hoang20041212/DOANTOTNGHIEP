<?php

namespace App\Policies;

use App\Models\Conversation;
use App\Models\User;

class ConversationPolicy
{
    public function view(User $user, Conversation $conversation): bool
    {
        return $conversation->hasMember($user->id);
    }

    public function send(User $user, Conversation $conversation): bool
    {
        return $conversation->hasMember($user->id);
    }

    public function manage(User $user, Conversation $conversation): bool
    {
        return $conversation->type === 'group' && $conversation->isManager($user->id);
    }

    public function own(User $user, Conversation $conversation): bool
    {
        return $conversation->type === 'group' && $conversation->roleOf($user->id) === 'owner';
    }
}
