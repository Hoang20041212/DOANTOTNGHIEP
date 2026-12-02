<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class RefreshToken extends Model
{
    use HasUlids;

    protected $fillable = ['user_id', 'family_id', 'access_token_hash', 'refresh_token_hash', 'access_expires_at', 'expires_at', 'revoked_at', 'replaced_by_token_id', 'user_agent', 'ip_address', 'last_active_at', 'session_created_at', 'device_name'];

    protected $hidden = ['access_token_hash', 'refresh_token_hash'];

    protected function casts(): array
    {
        return ['last_active_at' => 'datetime', 'session_created_at' => 'datetime', 'access_expires_at' => 'datetime', 'expires_at' => 'datetime', 'revoked_at' => 'datetime'];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
