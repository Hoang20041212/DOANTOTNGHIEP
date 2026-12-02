<?php

namespace App\Models;

use Database\Factories\UserFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;

class User extends Authenticatable
{
    /** @use HasFactory<UserFactory> */
    use HasFactory, HasUlids, Notifiable, SoftDeletes;

    protected $fillable = ['username', 'email', 'password', 'display_name', 'avatar_url', 'cover_url', 'bio', 'location', 'website', 'is_verified', 'is_private', 'message_privacy', 'default_moment_visibility', 'show_activity_status', 'account_status', 'role', 'suspension_reason', 'suspended_until', 'last_active_at', 'email_verified_at'];

    protected $hidden = ['password'];

    protected function casts(): array
    {
        return ['email_verified_at' => 'datetime', 'last_active_at' => 'datetime', 'suspended_until' => 'datetime', 'is_verified' => 'boolean', 'is_private' => 'boolean', 'show_activity_status' => 'boolean', 'password' => 'hashed'];
    }

    public function posts(): HasMany
    {
        return $this->hasMany(Post::class, 'author_id');
    }

    public function comments(): HasMany
    {
        return $this->hasMany(Comment::class);
    }

    public function moments(): HasMany
    {
        return $this->hasMany(Moment::class);
    }

    public function refreshTokens(): HasMany
    {
        return $this->hasMany(RefreshToken::class);
    }

    public function followers(): BelongsToMany
    {
        return $this->belongsToMany(self::class, 'follows', 'following_id', 'follower_id')->withPivot('created_at');
    }

    public function following(): BelongsToMany
    {
        return $this->belongsToMany(self::class, 'follows', 'follower_id', 'following_id')->withPivot('created_at');
    }

    public function likedPosts(): BelongsToMany
    {
        return $this->belongsToMany(Post::class, 'post_likes')->withPivot('created_at');
    }

    public function savedPosts(): BelongsToMany
    {
        return $this->belongsToMany(Post::class, 'saved_posts')->withPivot('created_at');
    }

    public function conversations(): BelongsToMany
    {
        return $this->belongsToMany(Conversation::class, 'conversation_members')->withPivot(['joined_at', 'last_read_message_id', 'last_delivered_message_id', 'is_muted'])->withTimestamps();
    }

    public function sentMessages(): HasMany
    {
        return $this->hasMany(Message::class, 'sender_id');
    }

    public function shop(): HasOne
    {
        return $this->hasOne(Shop::class, 'owner_user_id');
    }

    public function cart(): HasOne
    {
        return $this->hasOne(Cart::class);
    }

    public function addresses(): HasMany
    {
        return $this->hasMany(Address::class);
    }

    public function orders(): HasMany
    {
        return $this->hasMany(Order::class);
    }

    public function notifications(): HasMany
    {
        return $this->hasMany(Notification::class);
    }

    public function notificationPreference(): HasOne
    {
        return $this->hasOne(NotificationPreference::class);
    }

    public function deviceTokens(): HasMany
    {
        return $this->hasMany(DeviceToken::class);
    }

    public function favoriteProducts(): BelongsToMany
    {
        return $this->belongsToMany(Product::class, 'product_favorites')->withPivot('created_at');
    }

    public function blockedUsers(): BelongsToMany
    {
        return $this->belongsToMany(self::class, 'blocked_users', 'blocker_id', 'blocked_id')->withPivot('created_at');
    }

    public function hiddenPosts(): BelongsToMany
    {
        return $this->belongsToMany(Post::class, 'hidden_posts')->withPivot('created_at');
    }

    public function warnings(): HasMany
    {
        return $this->hasMany(UserWarning::class);
    }

    public function restrictions(): HasMany
    {
        return $this->hasMany(UserRestriction::class);
    }

    public function searchHistories(): HasMany
    {
        return $this->hasMany(SearchHistory::class);
    }

    public function mentions(): HasMany
    {
        return $this->hasMany(Mention::class, 'mentioned_user_id');
    }

    public function isSuspended(): bool
    {
        if ($this->account_status !== 'suspended') {
            return false;
        }
        if ($this->suspended_until && $this->suspended_until->isPast()) {
            $this->forceFill(['account_status' => 'active', 'suspension_reason' => null, 'suspended_until' => null])->save();

            return false;
        }

        return true;
    }

    public function hasActiveRestriction(string $type): bool
    {
        return $this->restrictions()->where('type', $type)->whereNull('revoked_at')
            ->where('starts_at', '<=', now())->where(fn ($q) => $q->whereNull('expires_at')->orWhere('expires_at', '>', now()))->exists();
    }
}
