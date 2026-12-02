<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class AuthUserResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id, 'username' => $this->username, 'email' => $this->email,
            'display_name' => $this->display_name, 'avatar_url' => $this->avatar_url,
            'is_verified' => $this->is_verified, 'account_status' => $this->account_status,
            'role' => $this->role, 'suspension_reason' => $this->suspension_reason,
            'suspended_until' => $this->suspended_until?->toISOString(),
            'created_at' => $this->created_at?->toISOString(),
        ];
    }
}
