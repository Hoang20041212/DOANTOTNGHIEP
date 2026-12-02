<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class NotificationPreference extends Model
{
    use HasUlids;

    public const EDITABLE = ['social_interactions', 'followers', 'comments_replies', 'messages', 'moments', 'orders_shopping', 'push_enabled'];

    protected $fillable = ['user_id', ...self::EDITABLE];

    protected function casts(): array
    {
        return [
            'social_interactions' => 'boolean', 'followers' => 'boolean', 'comments_replies' => 'boolean',
            'messages' => 'boolean', 'moments' => 'boolean', 'orders_shopping' => 'boolean', 'push_enabled' => 'boolean',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
