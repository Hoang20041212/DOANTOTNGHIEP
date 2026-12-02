<?php

namespace App\Services;

use App\Events\NotificationCreated;
use App\Jobs\SendNotificationPush;
use App\Models\Notification;
use App\Models\NotificationPreference;
use App\Models\User;
use App\Support\BroadcastsSafely;
use App\Support\NotificationType;
use Illuminate\Support\Facades\DB;

class NotificationService
{
    use BroadcastsSafely;

    public function create(User|string $recipient, ?User $actor, string $type, ?string $referenceType, ?string $referenceId, string $title, string $body, array $data = [], bool $dedupe = false, ?string $groupKey = null, string $priority = 'normal'): ?Notification
    {
        $userId = $recipient instanceof User ? $recipient->id : $recipient;
        if ($actor?->id === $userId) {
            return null;
        }
        if ($actor && DB::table('blocked_users')->where(fn ($query) => $query
            ->where(['blocker_id' => $userId, 'blocked_id' => $actor->id])
            ->orWhere(['blocker_id' => $actor->id, 'blocked_id' => $userId]))->exists()) {
            return null;
        }

        $category = NotificationType::category($type);
        if (! NotificationType::mandatory($type)) {
            $preferences = NotificationPreference::firstOrCreate(['user_id' => $userId]);
            if ($preferences->{$category} === false) {
                return null;
            }
        }

        $attributes = ['user_id' => $userId, 'actor_id' => $actor?->id, 'type' => $type, 'category' => $category, 'reference_type' => $referenceType, 'reference_id' => $referenceId, 'group_key' => $groupKey];
        if ($dedupe) {
            $existing = Notification::query()->where($attributes)->where('created_at', '>=', now()->subDays(30))->latest()->first();
            if ($existing) {
                $existing->update(['title' => $title, 'body' => $body, 'data' => $data ?: null, 'priority' => $priority, 'is_read' => false, 'read_at' => null, 'created_at' => now()]);
                $notification = $existing->fresh('actor');
                $this->deliver($notification);

                return $notification;
            }
        }

        $notification = Notification::create([...$attributes, 'priority' => $priority, 'title' => $title, 'body' => $body, 'data' => $data ?: null])->load('actor');
        $this->deliver($notification);

        return $notification;
    }

    private function deliver(Notification $notification): void
    {
        $this->broadcastSafely(new NotificationCreated($notification));
        if (! config('services.fcm.enabled')) {
            return;
        }
        $pushEnabled = NotificationPreference::query()->where('user_id', $notification->user_id)->value('push_enabled');
        if ($pushEnabled === false) {
            return;
        }
        try {
            SendNotificationPush::dispatch($notification->id);
        } catch (\Throwable $exception) {
            report($exception);
        }
    }
}
