<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class CommentResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return ['id' => $this->id, 'post_id' => $this->post_id, 'parent_comment_id' => $this->parent_comment_id, 'author' => new UserSummaryResource($this->whenLoaded('user')), 'content' => $this->content, 'like_count' => 0, 'mentions' => $this->whenLoaded('mentions', fn () => $this->mentions->filter(fn ($mention) => $mention->mentionedUser)->map(fn ($mention) => ['user_id' => $mention->mentioned_user_id, 'username' => $mention->mentionedUser->username])->values()), 'created_at' => $this->created_at?->toISOString(), 'updated_at' => $this->updated_at?->toISOString()];
    }
}
