<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class NotificationResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id, 'type' => $this->type,
            'category' => $this->category,
            'actor' => $this->actor ? (new UserSummaryResource($this->actor))->resolve($request) : null,
            'reference_type' => $this->reference_type, 'reference_id' => $this->reference_id,
            'title' => $this->title, 'body' => $this->body, 'data' => $this->data,
            'group_key' => $this->group_key, 'priority' => $this->priority,
            'deep_link' => $this->deepLink(),
            'is_read' => $this->is_read, 'created_at' => $this->created_at?->toISOString(), 'read_at' => $this->read_at?->toISOString(),
        ];
    }

    private function deepLink(): array
    {
        $route = match ($this->reference_type) {
            'user' => 'profile', 'post' => 'post', 'conversation' => 'conversation',
            'order', 'payment' => 'order', 'moderation_status' => 'account_status',
            default => 'notification_detail',
        };

        return ['route' => $route, 'target_id' => $this->reference_id, 'fallback' => 'Nội dung này không còn khả dụng.'];
    }
}
