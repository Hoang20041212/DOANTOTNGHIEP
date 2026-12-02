<?php

namespace App\Services;

use App\Models\AuditLog;
use App\Models\Comment;
use App\Models\Moment;
use App\Models\Post;
use App\Models\Product;
use App\Models\Report;
use App\Models\Shop;
use App\Models\User;
use App\Models\UserRestriction;
use App\Models\UserWarning;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class AdminModerationService
{
    public function __construct(private readonly NotificationService $notifications) {}

    public function audit(Request $request, string $action, Model|string|null $target = null, array $metadata = []): AuditLog
    {
        $actor = $request->user();

        return AuditLog::create([
            'actor_user_id' => $actor?->id,
            'actor_role' => $actor?->role ?? 'system',
            'action' => $action,
            'target_type' => $target instanceof Model ? class_basename($target) : ($target ?: null),
            'target_id' => $target instanceof Model ? (string) $target->getKey() : null,
            'metadata' => $this->sanitize($metadata) ?: null,
            'ip_address' => $request->ip(),
            'created_at' => now(),
        ]);
    }

    public function warn(Request $request, User $user, string $reason, ?string $targetType = null, ?string $targetId = null, bool $private = false): UserWarning
    {
        return DB::transaction(function () use ($request, $user, $reason, $targetType, $targetId, $private): UserWarning {
            $warning = UserWarning::create(['user_id' => $user->id, 'issued_by' => $request->user()->id, 'reason' => $reason, 'target_type' => $targetType, 'target_id' => $targetId, 'is_private' => $private]);
            $body = $private ? 'Vui lòng xem lại Tiêu chuẩn cộng đồng của Lume.' : $reason;
            $this->notifications->create($user, $request->user(), 'account_warning', 'moderation_status', $warning->id, 'Tài khoản của bạn đã nhận một cảnh báo.', $body, ['action' => 'warning'], true);
            $this->audit($request, 'USER_WARNED', $user, ['warning_id' => $warning->id, 'target_type' => $targetType, 'target_id' => $targetId]);

            return $warning;
        });
    }

    public function suspend(Request $request, User $user, string $reason, ?string $expiresAt): void
    {
        abort_if($user->role === 'admin' && $request->user()->role !== 'admin', 403);
        DB::transaction(function () use ($request, $user, $reason, $expiresAt): void {
            $user->update(['account_status' => 'suspended', 'suspension_reason' => $reason, 'suspended_until' => $expiresAt]);
            $this->notifications->create($user, $request->user(), 'account_suspended', 'moderation_status', $user->id, 'Tài khoản của bạn đang bị hạn chế.', $reason, ['action' => 'suspended', 'expires_at' => $expiresAt], true);
            $this->audit($request, 'USER_SUSPENDED', $user, ['expires_at' => $expiresAt, 'reason' => $reason]);
        });
    }

    public function unsuspend(Request $request, User $user, string $reason): void
    {
        DB::transaction(function () use ($request, $user, $reason): void {
            $user->update(['account_status' => 'active', 'suspension_reason' => null, 'suspended_until' => null]);
            $this->notifications->create($user, $request->user(), 'account_unsuspended', 'moderation_status', $user->id, 'Tài khoản của bạn đã được khôi phục.', $reason, ['action' => 'unsuspended'], true);
            $this->audit($request, 'USER_UNSUSPENDED', $user, ['reason' => $reason]);
        });
    }

    public function restrict(Request $request, User $user, string $type, string $reason, ?string $expiresAt): UserRestriction
    {
        $restriction = UserRestriction::create(['user_id' => $user->id, 'issued_by' => $request->user()->id, 'type' => $type, 'reason' => $reason, 'starts_at' => now(), 'expires_at' => $expiresAt]);
        $this->notifications->create($user, $request->user(), 'account_restricted', 'moderation_status', $restriction->id, 'Tài khoản của bạn đang bị hạn chế.', $reason, ['action' => 'restricted', 'type' => $type, 'expires_at' => $expiresAt]);
        $this->audit($request, 'USER_RESTRICTED', $user, ['restriction_id' => $restriction->id, 'type' => $type, 'expires_at' => $expiresAt]);

        return $restriction;
    }

    public function removeContent(Request $request, string $type, string $id, string $reason): Model
    {
        $class = match ($type) {
            'post' => Post::class, 'comment' => Comment::class, 'moment' => Moment::class, 'product' => Product::class, default => abort(422)
        };
        $content = $class::withTrashed()->findOrFail($id);
        DB::transaction(function () use ($request, $content, $type, $reason): void {
            $content->forceFill(['removed_by' => $request->user()->id, 'removed_at' => now(), 'removal_reason' => $reason])->save();
            if (! $content->trashed()) {
                $content->delete();
            }
            $owner = $this->ownerOf($content);
            if ($owner) {
                $this->notifications->create($owner, $request->user(), 'content_removed', 'moderation_status', $content->id, ucfirst($type).' của bạn đã bị gỡ.', $reason, ['action' => 'content_removed', 'target_type' => $type]);
            }
            $this->audit($request, 'CONTENT_REMOVED', $content, ['content_type' => $type, 'reason' => $reason]);
        });

        return $content;
    }

    public function restoreContent(Request $request, string $type, string $id, string $reason): Model
    {
        $class = match ($type) {
            'post' => Post::class, 'comment' => Comment::class, 'moment' => Moment::class, 'product' => Product::class, default => abort(422)
        };
        $content = $class::withTrashed()->findOrFail($id);
        DB::transaction(function () use ($request, $content, $type, $reason): void {
            $content->restore();
            $content->forceFill(['removed_by' => null, 'removed_at' => null, 'removal_reason' => null])->save();
            $this->audit($request, 'CONTENT_RESTORED', $content, ['content_type' => $type, 'reason' => $reason]);
        });

        return $content;
    }

    public function setShopStatus(Request $request, Shop $shop, string $status, string $reason): void
    {
        DB::transaction(function () use ($request, $shop, $status, $reason): void {
            $shop->update(['status' => $status, 'moderated_by' => $request->user()->id, 'moderated_at' => now(), 'moderation_reason' => $reason]);
            $action = $status === 'active' ? 'SHOP_REACTIVATED' : 'SHOP_SUSPENDED';
            $title = $status === 'active' ? 'Gian hàng của bạn đã được kích hoạt lại.' : 'Gian hàng của bạn đã bị tạm ngưng.';
            $this->notifications->create($shop->owner_user_id, $request->user(), $status === 'active' ? 'shop_reactivated' : 'shop_suspended', 'moderation_status', $shop->id, $title, $reason, ['action' => strtolower($action)]);
            $this->audit($request, $action, $shop, ['reason' => $reason]);
        });
    }

    public function reviewReport(Request $request, Report $report): void
    {
        $report->update(['status' => 'reviewing', 'reviewed_by' => $request->user()->id, 'reviewed_at' => now()]);
        $this->audit($request, 'REPORT_REVIEW_STARTED', $report);
    }

    public function resolveReport(Request $request, Report $report, string $status, string $resolution, ?string $note): void
    {
        $report->update(['status' => $status, 'reviewed_by' => $request->user()->id, 'reviewed_at' => now(), 'resolution' => $resolution, 'internal_note' => $note]);
        $this->audit($request, $status === 'rejected' ? 'REPORT_DISMISSED' : 'REPORT_RESOLVED', $report, ['resolution' => $resolution]);
    }

    private function ownerOf(Model $target): ?User
    {
        $id = match (true) {
            $target instanceof Post => $target->author_id,
            $target instanceof Comment, $target instanceof Moment => $target->user_id,
            $target instanceof Product => $target->shop?->owner_user_id,
            default => null,
        };

        return $id ? User::find($id) : null;
    }

    private function sanitize(array $metadata): array
    {
        return collect($metadata)->except(['password', 'token', 'secret', 'request_payload', 'response_payload', 'raw_response'])->all();
    }
}
