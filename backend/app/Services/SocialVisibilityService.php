<?php

namespace App\Services;

use App\Models\Post;
use App\Models\Product;
use App\Models\Shop;
use App\Models\User;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

final class SocialVisibilityService
{
    public function blockedIds(User $viewer): Collection
    {
        return DB::table('blocked_users')->where('blocker_id', $viewer->id)->pluck('blocked_id')
            ->merge(DB::table('blocked_users')->where('blocked_id', $viewer->id)->pluck('blocker_id'))->unique()->values();
    }

    public function users(User $viewer): Builder
    {
        return User::query()->where('account_status', 'active')->whereNull('deleted_at')
            ->whereNotIn('id', $this->blockedIds($viewer));
    }

    public function posts(User $viewer): Builder
    {
        $following = $viewer->following()->select('users.id');

        return Post::query()
            ->whereNull('removed_at')
            ->whereHas('author', fn (Builder $author) => $author->where('account_status', 'active')->whereNull('deleted_at'))
            ->whereNotIn('author_id', $this->blockedIds($viewer))
            ->where(function (Builder $query) use ($viewer, $following): void {
                $query->where('visibility', 'public')
                    ->orWhere('author_id', $viewer->id)
                    ->orWhere(fn (Builder $followers) => $followers->where('visibility', 'followers')->whereIn('author_id', $following));
            });
    }

    public function canViewPost(User $viewer, Post $post): bool
    {
        return $this->posts($viewer)->whereKey($post->id)->exists();
    }

    public function shops(User $viewer): Builder
    {
        return Shop::query()->where('status', 'active')->whereNull('deleted_at')
            ->whereNotIn('owner_user_id', $this->blockedIds($viewer))
            ->whereHas('owner', fn (Builder $owner) => $owner->where('account_status', 'active')->where('is_verified', true)->whereNull('deleted_at'));
    }

    public function products(User $viewer): Builder
    {
        return Product::query()->where('status', 'active')->whereNull('removed_at')->whereNull('deleted_at')
            ->where('stock', '>', 0)
            ->whereHas('shop', fn (Builder $shop) => $shop->whereIn('id', $this->shops($viewer)->select('shops.id')));
    }
}
