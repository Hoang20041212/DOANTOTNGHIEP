<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Conversation extends Model
{
    use HasUlids;

    protected $fillable = ['type', 'direct_key', 'name', 'description', 'avatar_url', 'avatar_media_id', 'created_by', 'last_message_id'];

    public function members(): BelongsToMany
    {
        return $this->belongsToMany(User::class, 'conversation_members')->withPivot(['role', 'joined_at', 'last_read_message_id', 'last_delivered_message_id', 'is_muted'])->withTimestamps();
    }

    public function messages(): HasMany
    {
        return $this->hasMany(Message::class);
    }

    public function lastMessage(): BelongsTo
    {
        return $this->belongsTo(Message::class, 'last_message_id')->withTrashed();
    }

    public function creator(): BelongsTo
    {
        return $this->belongsTo(User::class, 'created_by');
    }

    public function avatarMedia(): BelongsTo
    {
        return $this->belongsTo(PostMedia::class, 'avatar_media_id');
    }

    public function hasMember(string $userId): bool
    {
        return $this->members()->whereKey($userId)->exists();
    }

    public function roleOf(string $userId): ?string
    {
        return $this->members()->whereKey($userId)->first()?->pivot?->role;
    }

    public function isManager(string $userId): bool
    {
        return in_array($this->roleOf($userId), ['owner', 'admin'], true);
    }

    public static function directKey(string $first, string $second): string
    {
        return collect([$first, $second])->sort()->implode(':');
    }
}
