<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class UserProfileResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id, 'username' => $this->username, 'display_name' => $this->display_name,
            'avatar_url' => $this->avatar_url, 'cover_url' => $this->cover_url, 'bio' => $this->bio,
            'location' => $this->location, 'website' => $this->website, 'is_verified' => $this->is_verified,
            'is_private' => (bool) $this->is_private,
            'message_privacy' => $this->when($request->user()?->id === $this->id, $this->message_privacy),
            'default_moment_visibility' => $this->when($request->user()?->id === $this->id, $this->default_moment_visibility),
            'show_activity_status' => (bool) $this->show_activity_status,
            'account_status' => $this->account_status,
            'post_count' => (int) ($this->posts_count ?? 0), 'follower_count' => (int) ($this->followers_count ?? 0),
            'following_count' => (int) ($this->following_count ?? 0), 'is_following' => (bool) ($this->is_following ?? false),
            'created_at' => $this->created_at?->toISOString(), 'updated_at' => $this->updated_at?->toISOString(),
        ];
    }
}
