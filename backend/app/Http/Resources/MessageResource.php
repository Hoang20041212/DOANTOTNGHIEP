<?php

namespace App\Http\Resources;

use App\Services\SocialVisibilityService;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class MessageResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $viewer = $request->user()?->id;
        $groups = $this->relationLoaded('reactions') ? $this->reactions->groupBy('reaction') : collect();
        $sharedPost = $this->relationLoaded('sharedPost') ? $this->sharedPost : null;
        $postAvailable = ! $this->deleted_at && $sharedPost && $request->user()
            ? app(SocialVisibilityService::class)->canViewPost($request->user(), $sharedPost)
            : false;

        return [
            'id' => $this->id,
            'conversation_id' => $this->conversation_id,
            'sender' => new UserSummaryResource($this->whenLoaded('sender')),
            'type' => $this->type,
            'content' => $this->deleted_at ? null : $this->content,
            'media' => $this->deleted_at || ! $this->relationLoaded('media') || ! $this->media ? null : (new MediaResource($this->media))->resolve($request),
            'moment' => $this->deleted_at || ! $this->relationLoaded('moment') || ! $this->moment ? null : [
                'id' => $this->moment->id,
                'owner_id' => $this->moment->user_id,
                'is_expired' => $this->moment->expires_at->isPast(),
                'caption' => $this->moment->expires_at->isFuture() ? $this->moment->caption : null,
                'media' => $this->moment->expires_at->isFuture() && $this->moment->media
                    ? (new MediaResource($this->moment->media))->resolve($request)
                    : null,
            ],
            'shared_post_available' => $this->shared_post_id ? $postAvailable : null,
            'shared_post' => $postAvailable ? [
                'id' => $sharedPost->id,
                'author' => new UserSummaryResource($sharedPost->author),
                'content' => $sharedPost->content,
                'media' => PostMediaResource::collection($sharedPost->media),
            ] : null,
            'reply_to' => $this->relationLoaded('replyTo') && $this->replyTo ? [
                'id' => $this->replyTo->id,
                'sender' => new UserSummaryResource($this->replyTo->sender),
                'type' => $this->replyTo->type,
                'content' => $this->replyTo->deleted_at ? null : $this->replyTo->content,
                'is_deleted' => (bool) $this->replyTo->deleted_at,
            ] : null,
            'reactions' => $groups->map(fn ($items, $reaction) => ['reaction' => $reaction, 'count' => $items->count(), 'reacted_by_me' => $items->contains('user_id', $viewer)])->values()->all(),
            'is_deleted' => (bool) $this->deleted_at,
            'created_at' => $this->created_at?->toISOString(),
            'updated_at' => $this->updated_at?->toISOString(),
        ];
    }
}
