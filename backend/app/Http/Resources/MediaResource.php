<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class MediaResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'url' => $this->url,
            'thumbnail_url' => $this->thumbnail_url,
            'type' => $this->type,
            'width' => $this->width,
            'height' => $this->height,
            'duration' => $this->duration === null ? null : (float) $this->duration,
        ];
    }
}
