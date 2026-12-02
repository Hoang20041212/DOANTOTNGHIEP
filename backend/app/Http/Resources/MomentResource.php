<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class MomentResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'user' => new UserSummaryResource($this->whenLoaded('user')),
            'media' => $this->relationLoaded('media') && $this->media ? new MediaResource($this->media) : [
                'id' => $this->media_id, 'url' => $this->media_url, 'thumbnail_url' => $this->media_url, 'type' => $this->media_type,
            ],
            'caption' => $this->caption,
            'visibility' => $this->visibility,
            'view_count' => (int) $this->view_count,
            'created_at' => $this->created_at?->toISOString(),
            'expires_at' => $this->expires_at?->toISOString(),
        ];
    }
}
