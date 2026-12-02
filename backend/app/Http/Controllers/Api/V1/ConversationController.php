<?php

namespace App\Http\Controllers\Api\V1;

use App\Events\ConversationDelivered;
use App\Events\ConversationRead;
use App\Events\ConversationUpdated;
use App\Events\MessageSent;
use App\Http\Controllers\Controller;
use App\Http\Requests\MarkConversationDeliveredRequest;
use App\Http\Requests\MarkConversationReadRequest;
use App\Http\Requests\StoreConversationRequest;
use App\Http\Requests\StoreGroupConversationRequest;
use App\Http\Requests\StoreMessageRequest;
use App\Http\Requests\TransferGroupOwnerRequest;
use App\Http\Requests\UpdateGroupConversationRequest;
use App\Http\Requests\UpdateGroupMembersRequest;
use App\Http\Resources\ConversationResource;
use App\Http\Resources\MessageResource;
use App\Models\Conversation;
use App\Models\Message;
use App\Models\Post;
use App\Models\PostMedia;
use App\Models\User;
use App\Services\NotificationService;
use App\Services\SocialSafetyService;
use App\Support\ApiResponse;
use App\Support\BroadcastsSafely;
use App\Support\CursorMeta;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

class ConversationController extends Controller
{
    use BroadcastsSafely;

    public function index(Request $request): JsonResponse
    {
        $paginator = Conversation::query()->whereHas('members', fn (Builder $q) => $q->where('users.id', $request->user()->id))
            ->with(['members', 'lastMessage' => fn ($q) => $q->withTrashed()->with($this->messageRelations())])
            ->orderByDesc('updated_at')->orderByDesc('id')->cursorPaginate(min(max($request->integer('limit', 20), 1), 100));

        return ApiResponse::success(ConversationResource::collection(collect($paginator->items()))->resolve($request), meta: CursorMeta::from($paginator));
    }

    public function store(StoreConversationRequest $request, SocialSafetyService $safety): JsonResponse
    {
        $otherId = $request->validated('member_ids')[0];
        $other = User::findOrFail($otherId);
        if (! $safety->mayMessage($request->user(), $other)) {
            return ApiResponse::error('Người dùng này không cho phép nhận tin nhắn', 'MESSAGE_NOT_ALLOWED', 403);
        }
        $key = Conversation::directKey($request->user()->id, $otherId);
        $existing = Conversation::query()->where('direct_key', $key)->first();
        $created = ! $existing;
        $conversation = $existing ?? DB::transaction(function () use ($request, $otherId, $key): Conversation {
            $conversation = Conversation::firstOrCreate(['direct_key' => $key], ['type' => 'direct']);
            $conversation->members()->syncWithoutDetaching([
                $request->user()->id => ['joined_at' => now(), 'created_at' => now(), 'updated_at' => now()],
                $otherId => ['joined_at' => now(), 'created_at' => now(), 'updated_at' => now()],
            ]);

            return $conversation;
        });

        return ApiResponse::success((new ConversationResource($this->present($conversation)))->resolve($request), $created ? 'Conversation created' : null, $created ? 201 : 200);
    }

    public function createGroup(StoreGroupConversationRequest $request): JsonResponse
    {
        $data = $request->validated();
        $media = $this->groupAvatarMedia($request, $data['media_id'] ?? null);
        if (($data['media_id'] ?? null) && ! $media) {
            return ApiResponse::error('Invalid group avatar media', 'VALIDATION_ERROR', 422, ['media_id' => ['Invalid media.']]);
        }

        [$conversation, $system] = DB::transaction(function () use ($request, $data, $media): array {
            $conversation = Conversation::create([
                'type' => 'group',
                'name' => trim($data['name']),
                'description' => $data['description'] ?? null,
                'avatar_media_id' => $media?->id,
                'avatar_url' => $media?->url,
                'created_by' => $request->user()->id,
            ]);
            $now = now();
            $members = [
                $request->user()->id => ['role' => 'owner', 'joined_at' => $now, 'created_at' => $now, 'updated_at' => $now],
            ];
            foreach (array_unique($data['member_ids']) as $userId) {
                $members[$userId] = ['role' => 'member', 'joined_at' => $now, 'created_at' => $now, 'updated_at' => $now];
            }
            $conversation->members()->attach($members);
            if ($media) {
                $media->update(['status' => 'attached_group']);
            }
            $system = $this->createSystemMessage($conversation, $request->user(), "{$request->user()->display_name} đã tạo nhóm.");

            return [$conversation, $system];
        });
        $system = $this->loadMessage($system);
        $this->broadcastSafely(new MessageSent($system));
        $this->broadcastSafely(new ConversationUpdated($conversation, 'created'));

        return ApiResponse::success((new ConversationResource($this->present($conversation)))->resolve($request), 'Group created', 201);
    }

    public function show(Request $request, Conversation $conversation): JsonResponse
    {
        Gate::authorize('view', $conversation);

        return ApiResponse::success((new ConversationResource($this->present($conversation)))->resolve($request));
    }

    public function update(UpdateGroupConversationRequest $request, Conversation $conversation): JsonResponse
    {
        Gate::authorize('manage', $conversation);
        $data = $request->validated();
        $media = array_key_exists('media_id', $data) ? $this->groupAvatarMedia($request, $data['media_id']) : null;
        if (($data['media_id'] ?? null) && ! $media) {
            return ApiResponse::error('Invalid group avatar media', 'VALIDATION_ERROR', 422, ['media_id' => ['Invalid media.']]);
        }
        $oldName = $conversation->name;
        [$conversation, $system] = DB::transaction(function () use ($conversation, $request, $data, $media, $oldName): array {
            $updates = [];
            foreach (['name', 'description', 'avatar_url'] as $field) {
                if (array_key_exists($field, $data)) {
                    $updates[$field] = $field === 'name' ? trim($data[$field]) : $data[$field];
                }
            }
            if (array_key_exists('media_id', $data)) {
                $updates['avatar_media_id'] = $media?->id;
                $updates['avatar_url'] = $media?->url;
                $media?->update(['status' => 'attached_group']);
            }
            $conversation->update($updates);
            $label = $oldName !== $conversation->name ? 'đã đổi tên nhóm.' : 'đã cập nhật ảnh nhóm.';
            $system = $this->createSystemMessage($conversation, $request->user(), "{$request->user()->display_name} {$label}");

            return [$conversation, $system];
        });
        $this->broadcastSafely(new MessageSent($this->loadMessage($system)));
        $this->broadcastSafely(new ConversationUpdated($conversation, 'updated'));

        return ApiResponse::success((new ConversationResource($this->present($conversation)))->resolve($request), 'Group updated');
    }

    public function addMembers(UpdateGroupMembersRequest $request, Conversation $conversation, NotificationService $notifications): JsonResponse
    {
        Gate::authorize('manage', $conversation);
        $existing = $conversation->members()->pluck('users.id')->all();
        $newIds = array_values(array_diff(array_unique($request->validated('user_ids')), $existing));
        if (count($existing) + count($newIds) > 50) {
            return ApiResponse::error('Group member limit is 50', 'VALIDATION_ERROR', 422, ['user_ids' => ['Member limit exceeded.']]);
        }
        if ($newIds === []) {
            return ApiResponse::success((new ConversationResource($this->present($conversation)))->resolve($request), 'No new members');
        }
        $names = User::query()->whereKey($newIds)->pluck('display_name')->implode(', ');
        $system = DB::transaction(function () use ($request, $conversation, $newIds, $names): Message {
            $now = now();
            $conversation->members()->attach(collect($newIds)->mapWithKeys(fn ($id) => [$id => ['role' => 'member', 'joined_at' => $now, 'created_at' => $now, 'updated_at' => $now]])->all());

            return $this->createSystemMessage($conversation, $request->user(), "{$request->user()->display_name} đã thêm {$names} vào nhóm.");
        });
        $this->broadcastSafely(new MessageSent($this->loadMessage($system)));
        $this->broadcastSafely(new ConversationUpdated($conversation, 'members_added'));
        foreach ($newIds as $userId) {
            $notifications->create($userId, $request->user(), 'group_member_added', 'conversation', $conversation->id, $conversation->name ?: 'Nhóm Lume', "{$request->user()->display_name} đã thêm bạn vào nhóm");
        }

        return ApiResponse::success((new ConversationResource($this->present($conversation)))->resolve($request), 'Members added');
    }

    public function removeMember(Request $request, Conversation $conversation, User $user): JsonResponse
    {
        Gate::authorize('manage', $conversation);
        $actorRole = $conversation->roleOf($request->user()->id);
        $targetRole = $conversation->roleOf($user->id);
        if (! $targetRole) {
            return ApiResponse::error('User is not a group member', 'NOT_FOUND', 404);
        }
        if ($targetRole === 'owner' || ($actorRole === 'admin' && $targetRole !== 'member')) {
            return ApiResponse::error('You cannot remove this member', 'FORBIDDEN', 403);
        }
        $system = DB::transaction(function () use ($request, $conversation, $user): Message {
            $system = $this->createSystemMessage($conversation, $request->user(), "{$request->user()->display_name} đã xóa {$user->display_name} khỏi nhóm.");
            $conversation->members()->detach($user->id);

            return $system;
        });
        $this->broadcastSafely(new MessageSent($this->loadMessage($system)));
        $this->broadcastSafely(new ConversationUpdated($conversation, 'member_removed'));

        return ApiResponse::success(null, 'Member removed');
    }

    public function leave(Request $request, Conversation $conversation): JsonResponse
    {
        Gate::authorize('view', $conversation);
        if ($conversation->type !== 'group') {
            return ApiResponse::error('Only group conversations can be left', 'VALIDATION_ERROR', 422);
        }
        if ($conversation->roleOf($request->user()->id) === 'owner') {
            return ApiResponse::error('Transfer ownership before leaving', 'OWNER_TRANSFER_REQUIRED', 422);
        }
        $system = DB::transaction(function () use ($request, $conversation): Message {
            $system = $this->createSystemMessage($conversation, $request->user(), "{$request->user()->display_name} đã rời nhóm.");
            $conversation->members()->detach($request->user()->id);

            return $system;
        });
        $this->broadcastSafely(new MessageSent($this->loadMessage($system)));
        $this->broadcastSafely(new ConversationUpdated($conversation, 'member_left'));

        return ApiResponse::success(null, 'Left group');
    }

    public function transferOwner(TransferGroupOwnerRequest $request, Conversation $conversation): JsonResponse
    {
        Gate::authorize('own', $conversation);
        $targetId = $request->validated('user_id');
        if (! $conversation->hasMember($targetId) || $targetId === $request->user()->id) {
            return ApiResponse::error('New owner must be another current member', 'VALIDATION_ERROR', 422, ['user_id' => ['Invalid owner.']]);
        }
        $target = User::findOrFail($targetId);
        $system = DB::transaction(function () use ($request, $conversation, $target): Message {
            DB::table('conversation_members')->where(['conversation_id' => $conversation->id, 'user_id' => $request->user()->id])->update(['role' => 'admin', 'updated_at' => now()]);
            DB::table('conversation_members')->where(['conversation_id' => $conversation->id, 'user_id' => $target->id])->update(['role' => 'owner', 'updated_at' => now()]);

            return $this->createSystemMessage($conversation, $request->user(), "{$target->display_name} đã trở thành chủ nhóm.");
        });
        $this->broadcastSafely(new MessageSent($this->loadMessage($system)));
        $this->broadcastSafely(new ConversationUpdated($conversation, 'owner_transferred'));

        return ApiResponse::success((new ConversationResource($this->present($conversation)))->resolve($request), 'Ownership transferred');
    }

    public function promoteAdmin(Request $request, Conversation $conversation, User $user): JsonResponse
    {
        return $this->setAdmin($request, $conversation, $user, true);
    }

    public function demoteAdmin(Request $request, Conversation $conversation, User $user): JsonResponse
    {
        return $this->setAdmin($request, $conversation, $user, false);
    }

    public function messages(Request $request, Conversation $conversation): JsonResponse
    {
        Gate::authorize('view', $conversation);
        $paginator = $conversation->messages()->withTrashed()->with($this->messageRelations())->orderByDesc('created_at')->orderByDesc('id')
            ->cursorPaginate(min(max($request->integer('limit', 30), 1), 100));

        return ApiResponse::success(MessageResource::collection(collect($paginator->items()))->resolve($request), meta: CursorMeta::from($paginator));
    }

    public function send(StoreMessageRequest $request, Conversation $conversation, NotificationService $notifications, SocialSafetyService $safety): JsonResponse
    {
        Gate::authorize('send', $conversation);
        if ($conversation->type === 'direct') {
            $other = $conversation->members()->whereKeyNot($request->user()->id)->first();
            if (! $other || ! $safety->mayMessage($request->user(), $other)) {
                return ApiResponse::error('Người dùng này không cho phép nhận tin nhắn', 'MESSAGE_NOT_ALLOWED', 403);
            }
        }
        $data = $request->validated();
        if (($data['reply_to_message_id'] ?? null) && ! Message::withTrashed()->whereKey($data['reply_to_message_id'])->where('conversation_id', $conversation->id)->exists()) {
            return ApiResponse::error('Reply target must belong to this conversation', 'VALIDATION_ERROR', 422, ['reply_to_message_id' => ['Invalid reply target.']]);
        }
        if (($data['type'] ?? null) === 'image') {
            $validMedia = PostMedia::query()->whereKey($data['media_id'])->where('user_id', $request->user()->id)->whereNull('post_id')->where('type', 'image')->where('status', 'temporary')->exists();
            if (! $validMedia) {
                return ApiResponse::error('Invalid or already used media', 'VALIDATION_ERROR', 422, ['media_id' => ['Invalid media.']]);
            }
        }
        if (($data['type'] ?? null) === 'post') {
            $sharedPost = Post::query()->find($data['shared_post_id']);
            if (! $sharedPost || Gate::denies('view', $sharedPost)) {
                return ApiResponse::error('Bài viết không khả dụng', 'POST_UNAVAILABLE', 403);
            }
        }
        $message = DB::transaction(function () use ($data, $conversation, $request): Message {
            $message = $conversation->messages()->create([...$data, 'sender_id' => $request->user()->id]);
            $conversation->update(['last_message_id' => $message->id, 'updated_at' => now()]);
            if ($message->media_id) {
                PostMedia::whereKey($message->media_id)->update(['status' => 'attached_message']);
            }

            return $message;
        });
        $message = $this->loadMessage($message);
        $this->broadcastSafely(new MessageSent($message));
        $conversation->loadMissing('members');
        $type = $conversation->type === 'group' ? 'group_message' : 'message';
        $title = $conversation->type === 'group' ? ($conversation->name ?: 'Nhóm Lume') : $request->user()->display_name;
        $preview = $message->type === 'text' ? mb_strimwidth((string) $message->content, 0, 120, '…') : 'Đã gửi một nội dung mới';
        $body = $conversation->type === 'group' ? "{$request->user()->display_name}: {$preview}" : $preview;
        foreach ($conversation->members as $member) {
            if ($member->id !== $request->user()->id && ! (bool) $member->pivot->is_muted) {
                $notifications->create($member, $request->user(), $type, 'conversation', $conversation->id, $title, $body, ['message_id' => $message->id]);
            }
        }

        return ApiResponse::success((new MessageResource($message))->resolve($request), 'Message sent', 201);
    }

    public function read(MarkConversationReadRequest $request, Conversation $conversation): JsonResponse
    {
        Gate::authorize('view', $conversation);
        $messageId = $request->validated('last_read_message_id');
        if (! Message::withTrashed()->whereKey($messageId)->where('conversation_id', $conversation->id)->exists()) {
            return ApiResponse::error('Read cursor must belong to this conversation', 'VALIDATION_ERROR', 422, ['last_read_message_id' => ['Invalid read cursor.']]);
        }
        DB::table('conversation_members')->where(['conversation_id' => $conversation->id, 'user_id' => $request->user()->id])->update([
            'last_read_message_id' => $messageId,
            'last_delivered_message_id' => $messageId,
            'updated_at' => now(),
        ]);
        $readAt = now()->toISOString();
        $this->broadcastSafely(new ConversationRead($conversation->id, $request->user()->id, $messageId, $readAt));

        return ApiResponse::success(['conversation_id' => $conversation->id, 'last_read_message_id' => $messageId, 'read_at' => $readAt]);
    }

    public function delivered(MarkConversationDeliveredRequest $request, Conversation $conversation): JsonResponse
    {
        Gate::authorize('view', $conversation);
        $messageId = $request->validated('last_delivered_message_id');
        $message = Message::withTrashed()->whereKey($messageId)->where('conversation_id', $conversation->id)->first();
        if (! $message || $message->sender_id === $request->user()->id) {
            return ApiResponse::error('Delivery cursor must be an incoming message in this conversation', 'VALIDATION_ERROR', 422, ['last_delivered_message_id' => ['Invalid delivery cursor.']]);
        }

        $membership = DB::table('conversation_members')->where([
            'conversation_id' => $conversation->id,
            'user_id' => $request->user()->id,
        ]);
        $cursors = $membership->first(['last_delivered_message_id', 'last_read_message_id']);
        $current = $cursors?->last_delivered_message_id;
        if ($cursors?->last_read_message_id && (! $current || strcmp($current, $cursors->last_read_message_id) < 0)) {
            $current = $cursors->last_read_message_id;
        }
        $deliveredAt = now()->toISOString();
        if (! $current || strcmp($current, $messageId) < 0) {
            $membership->update(['last_delivered_message_id' => $messageId, 'updated_at' => now()]);
            $this->broadcastSafely(new ConversationDelivered($conversation->id, $request->user()->id, $messageId, $deliveredAt));
            $current = $messageId;
        }

        return ApiResponse::success([
            'conversation_id' => $conversation->id,
            'last_delivered_message_id' => $current,
            'delivered_at' => $deliveredAt,
        ]);
    }

    private function present(Conversation $conversation): Conversation
    {
        return $conversation->load(['members', 'lastMessage' => fn ($q) => $q->withTrashed()->with($this->messageRelations())]);
    }

    private function loadMessage(Message $message): Message
    {
        return $message->load($this->messageRelations());
    }

    private function messageRelations(): array
    {
        return ['sender', 'media', 'moment.media', 'sharedPost.author', 'sharedPost.media', 'reactions', 'replyTo.sender'];
    }

    private function setAdmin(Request $request, Conversation $conversation, User $user, bool $promote): JsonResponse
    {
        Gate::authorize('own', $conversation);
        $role = $conversation->roleOf($user->id);
        if (! $role || $role === 'owner' || $user->id === $request->user()->id) {
            return ApiResponse::error('Target must be another current member', 'VALIDATION_ERROR', 422);
        }

        $nextRole = $promote ? 'admin' : 'member';
        if ($role === $nextRole) {
            return ApiResponse::success((new ConversationResource($this->present($conversation)))->resolve($request));
        }

        $system = DB::transaction(function () use ($request, $conversation, $user, $nextRole, $promote): Message {
            DB::table('conversation_members')->where([
                'conversation_id' => $conversation->id,
                'user_id' => $user->id,
            ])->update(['role' => $nextRole, 'updated_at' => now()]);
            $action = $promote ? 'đã trở thành quản trị viên.' : 'không còn là quản trị viên.';

            return $this->createSystemMessage($conversation, $request->user(), "{$user->display_name} {$action}");
        });
        $this->broadcastSafely(new MessageSent($this->loadMessage($system)));
        $this->broadcastSafely(new ConversationUpdated($conversation, $promote ? 'admin_promoted' : 'admin_demoted'));

        return ApiResponse::success((new ConversationResource($this->present($conversation)))->resolve($request), 'Member role updated');
    }

    private function groupAvatarMedia(Request $request, ?string $mediaId): ?PostMedia
    {
        if (! $mediaId) {
            return null;
        }

        return PostMedia::query()->whereKey($mediaId)
            ->where('user_id', $request->user()->id)
            ->whereNull('post_id')->where('type', 'image')->where('status', 'temporary')->first();
    }

    private function createSystemMessage(Conversation $conversation, User $actor, string $content): Message
    {
        $message = $conversation->messages()->create([
            'sender_id' => $actor->id,
            'type' => 'system',
            'content' => $content,
        ]);
        $conversation->update(['last_message_id' => $message->id, 'updated_at' => now()]);

        return $message;
    }
}
