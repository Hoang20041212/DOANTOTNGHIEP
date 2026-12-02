<?php

namespace App\Services;

use App\Models\CheckoutGroup;
use App\Models\User;
use App\Models\Voucher;
use App\Models\VoucherUsage;

class VoucherService
{
    public function calculate(?string $code, User $user, array $subtotalByShop, bool $lock = false): array
    {
        if (! $code) return ['code' => null, 'discount' => 0, 'by_shop' => []];
        $query = Voucher::query()->whereRaw('UPPER(code) = ?', [strtoupper(trim($code))]);
        if ($lock) $query->lockForUpdate();
        $voucher = $query->first();
        if (! $voucher || $voucher->status !== 'active') throw new \DomainException('VOUCHER_INVALID');
        if ($voucher->starts_at && $voucher->starts_at->isFuture()) throw new \DomainException('VOUCHER_NOT_STARTED');
        if ($voucher->expires_at && $voucher->expires_at->isPast()) throw new \DomainException('VOUCHER_EXPIRED');
        $activeReservations = $voucher->usages()->where('status', 'reserved')->count();
        if ($voucher->usage_limit !== null && $voucher->used_count + $activeReservations >= $voucher->usage_limit) throw new \DomainException('VOUCHER_USAGE_LIMIT');
        $userUses = $voucher->usages()->where('user_id', $user->id)->whereIn('status', ['reserved', 'consumed'])->count();
        if ($userUses >= $voucher->usage_per_user) throw new \DomainException('VOUCHER_USER_LIMIT');
        if ($voucher->type === 'shop') {
            if (! $voucher->shop_id || ! array_key_exists($voucher->shop_id, $subtotalByShop)) throw new \DomainException('VOUCHER_WRONG_SHOP');
            $eligible = (int) $subtotalByShop[$voucher->shop_id];
        } else {
            $eligible = array_sum($subtotalByShop);
        }
        if ($eligible < $voucher->min_order_value) throw new \DomainException('VOUCHER_MINIMUM_NOT_MET');
        $discount = $voucher->discount_type === 'fixed' ? $voucher->discount_value : intdiv($eligible * $voucher->discount_value, 100);
        if ($voucher->max_discount !== null) $discount = min($discount, $voucher->max_discount);
        $discount = min($discount, $eligible);
        $byShop = [];
        if ($voucher->type === 'shop') {
            $byShop[$voucher->shop_id] = $discount;
        } else {
            $remaining = $discount; $keys = array_keys($subtotalByShop); $total = array_sum($subtotalByShop);
            foreach ($keys as $index => $shopId) {
                $share = $index === array_key_last($keys) ? $remaining : intdiv($discount * $subtotalByShop[$shopId], $total);
                $byShop[$shopId] = $share; $remaining -= $share;
            }
        }
        return ['voucher' => $voucher, 'code' => $voucher->code, 'discount' => $discount, 'by_shop' => $byShop];
    }

    public function reserve(array $calculation, User $user, CheckoutGroup $group): ?VoucherUsage
    {
        if (! isset($calculation['voucher'])) return null;
        return VoucherUsage::create(['voucher_id' => $calculation['voucher']->id, 'user_id' => $user->id, 'checkout_group_id' => $group->id, 'status' => 'reserved', 'discount_amount' => $calculation['discount'], 'reserved_at' => now()]);
    }

    public function consume(CheckoutGroup $group): void
    {
        $usage = VoucherUsage::query()->where('checkout_group_id', $group->id)->where('status', 'reserved')->lockForUpdate()->first();
        if (! $usage) return;
        $voucher = Voucher::query()->lockForUpdate()->findOrFail($usage->voucher_id);
        $usage->update(['status' => 'consumed', 'consumed_at' => now()]);
        $voucher->increment('used_count');
    }

    public function release(CheckoutGroup $group): void
    {
        VoucherUsage::query()->where('checkout_group_id', $group->id)->where('status', 'reserved')->update(['status' => 'released', 'released_at' => now()]);
    }

    public function reReserve(CheckoutGroup $group): void
    {
        $usage = VoucherUsage::query()->where('checkout_group_id', $group->id)->where('status', 'released')->lockForUpdate()->first();
        if (! $usage) return;
        $voucher = Voucher::query()->lockForUpdate()->findOrFail($usage->voucher_id);
        $reserved = $voucher->usages()->where('status', 'reserved')->count();
        if ($voucher->status !== 'active' || ($voucher->expires_at && $voucher->expires_at->isPast()) || ($voucher->usage_limit !== null && $voucher->used_count + $reserved >= $voucher->usage_limit)) throw new \DomainException('VOUCHER_USAGE_LIMIT');
        $usage->update(['status' => 'reserved', 'reserved_at' => now(), 'released_at' => null]);
    }
}
