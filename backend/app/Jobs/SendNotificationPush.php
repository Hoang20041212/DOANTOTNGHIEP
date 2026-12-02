<?php

namespace App\Jobs;

use App\Contracts\PushGateway;
use App\Models\DeviceToken;
use App\Models\Notification;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Throwable;

class SendNotificationPush implements ShouldQueue
{
    use Queueable;

    public int $tries = 3;

    public array $backoff = [10, 60, 300];

    public function __construct(public string $notificationId)
    {
        $this->afterCommit();
    }

    public function handle(PushGateway $gateway): void
    {
        $notification = Notification::find($this->notificationId);
        if (! $notification) {
            return;
        }
        $tokens = DeviceToken::where('user_id', $notification->user_id)->pluck('token')->all();
        if ($tokens === []) {
            return;
        }
        $pushBody = match ($notification->category) {
            'messages' => 'Bạn có tin nhắn mới.',
            'moments' => 'Bạn có nội dung mới trong Lume.',
            default => $notification->body,
        };
        $result = $gateway->send($tokens, $notification->title, $pushBody, array_filter([
            'notification_id' => $notification->id, 'type' => $notification->type,
            'reference_type' => $notification->reference_type === 'payment' ? 'order' : $notification->reference_type,
            'reference_id' => $notification->reference_type === 'payment'
                ? ($notification->data['order_id'] ?? $notification->reference_id)
                : $notification->reference_id,
        ], fn ($value) => $value !== null));
        if ($result['invalid']) {
            DeviceToken::whereIn('token_hash', array_map(fn ($token) => hash('sha256', $token), $result['invalid']))->delete();
        }
        $notification->update(['pushed_at' => now()]);
    }

    public function failed(Throwable $exception): void
    {
        report($exception);
    }
}
