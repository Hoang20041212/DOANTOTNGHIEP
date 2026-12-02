<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ShopResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'slug' => $this->slug,
            'logo_url' => $this->logo_url,
            'cover_url' => $this->cover_url,
            'description' => $this->description,
            'phone' => $this->phone,
            'address' => $this->address,
            'rating' => (float) $this->rating,
            'status' => $this->status,
            'owner' => new UserSummaryResource($this->whenLoaded('owner')),
            'created_at' => $this->created_at?->toISOString(),
        ];
    }
}
