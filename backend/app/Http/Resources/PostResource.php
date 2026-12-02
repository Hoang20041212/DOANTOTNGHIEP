<?php

namespace App\Http\Resources;

use App\Services\SocialVisibilityService;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class PostResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $original = $this->relationLoaded('sharedPost') ? $this->sharedPost : null;
        $originalAvailable = $original && $request->user()
            ? app(SocialVisibilityService::class)->canViewPost($request->user(), $original)
            : false;

        return [
            'id' => $this->id, 'author' => new UserSummaryResource($this->whenLoaded('author')),
            'content' => $this->content, 'visibility' => $this->visibility, 'post_type' => $this->post_type ?? 'normal',
            'media' => PostMediaResource::collection($this->whenLoaded('media')),
            'like_count' => (int) ($this->liked_by_count ?? 0), 'comment_count' => (int) ($this->comments_count ?? 0),
            'share_count' => (int) ($this->reposts_count ?? 0), 'reposts_count' => (int) ($this->reposts_count ?? 0),
            'is_reposted' => (bool) ($this->is_reposted ?? false), 'is_liked' => (bool) ($this->is_liked ?? false), 'is_saved' => (bool) ($this->is_saved ?? false),
            'hashtags' => $this->whenLoaded('hashtags', fn () => $this->hashtags->map(fn ($tag) => ['id' => $tag->id, 'name' => $tag->name, 'normalized_name' => $tag->normalized_name])->values()),
            'mentions' => $this->whenLoaded('mentions', fn () => $this->mentions->filter(fn ($mention) => $mention->mentionedUser)->map(fn ($mention) => ['user_id' => $mention->mentioned_user_id, 'username' => $mention->mentionedUser->username])->values()),
            'original_available' => $this->shared_post_id ? $originalAvailable : null,
            'original_post' => $this->shared_post_id && $originalAvailable ? [
                'id' => $original->id,
                'author' => new UserSummaryResource($original->author),
                'content' => $original->content,
                'media' => PostMediaResource::collection($original->media),
                'visibility' => $original->visibility,
                'created_at' => $original->created_at?->toISOString(),
            ] : null,
            'is_pinned' => (bool) $this->is_pinned, 'pinned_at' => $this->pinned_at?->toISOString(), 'edited_at' => $this->edited_at?->toISOString(),
            'created_at' => $this->created_at?->toISOString(), 'updated_at' => $this->updated_at?->toISOString(),
        ];
    }
}
