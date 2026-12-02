<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Notification extends Model
{
    use HasUlids;

    public const TYPES = ['follow', 'post_like', 'post_comment', 'comment_reply', 'message', 'group_message', 'group_member_added', 'order_created', 'order_status', 'system'];

    protected $fillable = ['user_id', 'actor_id', 'type', 'category', 'reference_type', 'reference_id', 'group_key', 'priority', 'title', 'body', 'data', 'is_read', 'read_at', 'pushed_at'];

    protected function casts(): array
    {
        return ['data' => 'array', 'is_read' => 'boolean', 'read_at' => 'datetime', 'pushed_at' => 'datetime'];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function actor(): BelongsTo
    {
        return $this->belongsTo(User::class, 'actor_id');
    }
}
