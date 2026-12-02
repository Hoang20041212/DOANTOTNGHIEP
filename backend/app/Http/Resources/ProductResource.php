<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ProductResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $media = $this->whenLoaded('media', fn () => $this->media->map(fn ($item) => [
            'id' => $item->id,
            'type' => $item->type,
            'url' => $item->url,
            'thumbnail_url' => $item->thumbnail_url ?: $item->url,
            'width' => $item->width,
            'height' => $item->height,
        ])->values());
        $first = $this->relationLoaded('media') ? $this->media->first() : null;

        return [
            'id' => $this->id,
            'name' => $this->name,
            'thumbnail' => $first?->thumbnail_url ?: $first?->url,
            'price' => (int) $this->price,
            'original_price' => $this->original_price === null ? null : (int) $this->original_price,
            'rating' => (float) $this->rating,
            'sold_count' => (int) $this->sold_count,
            'stock' => (int) $this->stock,
            'is_favorite' => (bool) ($this->is_favorite ?? false),
            'shop' => new ShopResource($this->whenLoaded('shop')),
            'description' => $this->when($this->relationLoaded('category'), $this->description),
            'media' => $media,
            'category' => $this->whenLoaded('category', fn () => [
                'id' => $this->category->id,
                'name' => $this->category->name,
                'slug' => $this->category->slug,
                'icon' => $this->category->icon,
            ]),
            'status' => $this->status,
        ];
    }
}
