<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class UserSummaryResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'username' => $this->username,
            'display_name' => $this->display_name,
            'avatar_url' => $this->avatar_url,
            'is_verified' => $this->is_verified,
            'last_active_at' => $this->last_active_at?->toISOString(),
            'is_following' => $this->when($this->getAttribute('is_following') !== null, (bool) $this->getAttribute('is_following')),
        ];
    }
}
