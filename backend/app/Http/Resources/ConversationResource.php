<?php

namespace App\Http\Resources;

use App\Models\Message;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ConversationResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $membership = $this->members->firstWhere('id', $request->user()->id)?->pivot;
        $lastRead = $membership?->last_read_message_id;
        $unread = Message::query()->where('conversation_id', $this->id)->where('sender_id', '!=', $request->user()->id)
            ->when($lastRead, fn ($query) => $query->where('id', '>', $lastRead))->count();
        $otherMembership = $this->members->first(fn ($member) => $member->id !== $request->user()->id)?->pivot;
        $otherRead = $otherMembership?->last_read_message_id;
        $otherDelivered = $otherMembership?->last_delivered_message_id;
        $members = $this->members->map(function ($member) use ($request): array {
            return [
                ...(new UserSummaryResource($member))->resolve($request),
                'role' => $member->pivot?->role ?? 'member',
                'last_read_message_id' => $member->pivot?->last_read_message_id,
            ];
        })->values();
        $owner = $members->firstWhere('role', 'owner');

        return [
            'id' => $this->id,
            'type' => $this->type,
            'name' => $this->name,
            'description' => $this->description,
            'avatar_url' => $this->avatar_url,
            'created_by' => $this->created_by,
            'owner' => $owner,
            'members' => $members->all(),
            'member_count' => $members->count(),
            'current_user_role' => $membership?->role ?? 'member',
            'last_message' => $this->lastMessage ? (new MessageResource($this->lastMessage))->resolve($request) : null,
            'unread_count' => $unread,
            'last_read_message_id' => $lastRead,
            'other_last_read_message_id' => $otherRead,
            'other_last_delivered_message_id' => $otherDelivered,
            'is_muted' => (bool) ($membership?->is_muted ?? false),
            'created_at' => $this->created_at?->toISOString(),
            'updated_at' => $this->updated_at?->toISOString(),
        ];
    }
}
