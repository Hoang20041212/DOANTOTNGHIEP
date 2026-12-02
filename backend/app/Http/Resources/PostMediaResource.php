<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class PostMediaResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return ['id' => $this->id, 'type' => $this->type, 'url' => $this->url, 'thumbnail_url' => $this->thumbnail_url, 'width' => $this->width, 'height' => $this->height, 'duration' => $this->duration === null ? null : (float) $this->duration, 'sort_order' => $this->sort_order];
    }
}
