<?php

namespace App\Support;

final class NotificationType
{
    public const MANDATORY = ['account_warning', 'account_suspended', 'account_unsuspended', 'content_removed', 'payment_success', 'payment_failed', 'payment_expired', 'order_delivered', 'order_cancelled'];

    public static function category(string $type): string
    {
        return match (true) {
            in_array($type, ['post_like', 'post_share', 'post_mention', 'comment_mention', 'post_repost', 'post_quote'], true) => 'social_interactions',
            in_array($type, ['follow', 'follow_request', 'follow_accepted'], true) => 'followers',
            in_array($type, ['post_comment', 'comment_reply'], true) => 'comments_replies',
            in_array($type, ['message', 'new_message', 'group_message', 'group_member_added', 'message_reaction'], true) => 'messages',
            str_starts_with($type, 'moment_') => 'moments',
            str_starts_with($type, 'order_') || str_starts_with($type, 'seller_') || str_starts_with($type, 'shipment_') || str_starts_with($type, 'payment_') || in_array($type, ['new_order', 'product_removed', 'shop_suspended', 'shop_reactivated'], true) => 'orders_shopping',
            default => 'mandatory_system',
        };
    }

    public static function mandatory(string $type): bool
    {
        return in_array($type, self::MANDATORY, true) || self::category($type) === 'mandatory_system';
    }
}
