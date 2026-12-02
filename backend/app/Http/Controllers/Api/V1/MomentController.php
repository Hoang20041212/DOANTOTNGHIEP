<?php

namespace App\Http\Controllers\Api\V1;

use App\Events\ConversationUpdated;
use App\Events\MessageSent;
use App\Http\Controllers\Controller;
use App\Http\Requests\StoreMomentRequest;
use App\Http\Resources\MessageResource;
use App\Http\Resources\MomentResource;
use App\Models\Conversation;
use App\Models\Moment;
use App\Models\PostMedia;
use App\Services\NotificationService;
use App\Services\SocialSafetyService;
use App\Support\ApiResponse;
use App\Support\BroadcastsSafely;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

class MomentController extends Controller
{
    use BroadcastsSafely;

    public function index(Request $request): JsonResponse
    {
        $moments = Moment::query()->with(['user', 'media'])
            ->where('expires_at', '>', now())
            ->orderByRaw('CASE WHEN user_id = ? THEN 0 ELSE 1 END', [$request->user()->id])
            ->latest()->limit(250)->get()
            ->filter(fn (Moment $moment): bool => Gate::forUser($request->user())->allows('view', $moment))
            ->values();

        return ApiResponse::success(MomentResource::collection($moments)->resolve($request));
    }

    public function update(Request $request, Moment $moment): JsonResponse
    {
        if (Gate::denies('update', $moment)) {
            return ApiResponse::error('Bạn không có quyền sửa Moment này', 'FORBIDDEN', 403);
        }
        $data = $request->validate(['visibility' => ['required', 'in:public,followers,friends,private']]);
        $moment->update($data);

        return ApiResponse::success((new MomentResource($moment->load(['user', 'media'])))->resolve($request), 'Đã cập nhật quyền riêng tư');
    }

    public function store(StoreMomentRequest $request): JsonResponse
    {
        $media = PostMedia::query()->whereKey($request->validated('media_id'))
            ->where('user_id', $request->user()->id)->where('status', 'temporary')->first();
        if (! $media) {
            return ApiResponse::error('Media không hợp lệ hoặc không thuộc về bạn', 'VALIDATION_ERROR', 422, ['media_id' => ['Media không hợp lệ hoặc đã được sử dụng.']]);
        }

        $moment = DB::transaction(function () use ($request, $media): Moment {
            $moment = Moment::create([
                'user_id' => $request->user()->id,
                'media_id' => $media->id,
                'media_url' => $media->url,
                'media_type' => $media->type,
                'caption' => $request->validated('caption'),
                'visibility' => $request->validated('visibility', $request->user()->default_moment_visibility),
                'expires_at' => now()->addDay(),
            ]);
            $media->update(['status' => 'attached_moment']);

            return $moment;
        });

        return ApiResponse::success((new MomentResource($moment->load(['user', 'media'])))->resolve($request), 'Tạo Moment thành công', 201);
    }

    public function destroy(Moment $moment): Response|JsonResponse
    {
        if (Gate::denies('delete', $moment)) {
            return ApiResponse::error('Bạn không có quyền xóa Moment này', 'FORBIDDEN', 403);
        }
        DB::transaction(function () use ($moment): void {
            $moment->media?->update(['status' => 'orphaned']);
            // Owner deletion keeps the existing product behavior (hard delete).
            // Administrative moderation uses AdminModerationService and soft-deletes
            // the Moment so it remains available in the audit/history screens.
            $moment->forceDelete();
        });

        return response()->noContent();
    }

    public function view(Request $request, Moment $moment): JsonResponse
    {
        if (Gate::denies('view', $moment)) {
            return ApiResponse::error('Bạn không có quyền xem Moment này', 'FORBIDDEN', 403);
        }
        if ($moment->user_id !== $request->user()->id) {
            $created = DB::table('moment_views')->insertOrIgnore(['moment_id' => $moment->id, 'viewer_id' => $request->user()->id, 'viewed_at' => now()]);
            if ($created) {
                $moment->increment('view_count');
            }
        }

        return ApiResponse::success(['moment_id' => $moment->id, 'viewed' => true]);
    }

    public function viewers(Request $request, Moment $moment): JsonResponse
    {
        if ($moment->user_id !== $request->user()->id) {
            return ApiResponse::error('Bạn không có quyền xem danh sách người xem', 'FORBIDDEN', 403);
        }
        $viewers = $moment->viewers()->orderByDesc('moment_views.viewed_at')->get();

        return ApiResponse::success($viewers->map(fn ($user) => ['id' => $user->id, 'display_name' => $user->display_name, 'username' => $user->username, 'avatar_url' => $user->avatar_url, 'viewed_at' => $user->pivot->viewed_at ? Carbon::parse($user->pivot->viewed_at)->toISOString() : null])->values());
    }

    public function reply(
        Request $request,
        Moment $moment,
        SocialSafetyService $safety,
        NotificationService $notifications,
    ): JsonResponse {
        if (Gate::denies('view', $moment)) {
            return ApiResponse::error('Bạn không có quyền xem Moment này', 'FORBIDDEN', 403);
        }
        if ($moment->user_id === $request->user()->id) {
            return ApiResponse::error('Không thể tự trả lời Moment của chính mình', 'VALIDATION_ERROR', 422);
        }
        if (! $safety->mayMessage($request->user(), $moment->user)) {
            return ApiResponse::error('Người dùng này không cho phép nhận tin nhắn', 'MESSAGE_NOT_ALLOWED', 403);
        }
        $data = $request->validate(['content' => ['required', 'string', 'max:5000']]);
        $key = Conversation::directKey($request->user()->id, $moment->user_id);
        [$conversation, $message] = DB::transaction(function () use ($request, $moment, $data, $key): array {
            $conversation = Conversation::query()->firstOrCreate(['direct_key' => $key], ['type' => 'direct']);
            $now = now();
            $conversation->members()->syncWithoutDetaching([
                $request->user()->id => ['joined_at' => $now, 'created_at' => $now, 'updated_at' => $now],
                $moment->user_id => ['joined_at' => $now, 'created_at' => $now, 'updated_at' => $now],
            ]);
            $message = $conversation->messages()->create([
                'sender_id' => $request->user()->id,
                'type' => 'text',
                'content' => trim($data['content']),
                'moment_id' => $moment->id,
            ]);
            $conversation->update(['last_message_id' => $message->id, 'updated_at' => now()]);

            return [$conversation, $message];
        });
        $message->load(['sender', 'moment.media', 'reactions', 'replyTo.sender']);
        $this->broadcastSafely(new MessageSent($message));
        $this->broadcastSafely(new ConversationUpdated($conversation, 'moment_reply'));
        $notifications->create(
            $moment->user_id,
            $request->user(),
            'message',
            'conversation',
            $conversation->id,
            $request->user()->display_name,
            trim($data['content']),
            ['message_id' => $message->id, 'moment_id' => $moment->id],
        );

        return ApiResponse::success([
            'conversation_id' => $conversation->id,
            'message' => (new MessageResource($message))->resolve($request),
        ], 'Đã trả lời Moment', 201);
    }

    public function react(Request $request, Moment $moment, NotificationService $notifications): JsonResponse
    {
        if (Gate::denies('view', $moment)) {
            return ApiResponse::error('Bạn không có quyền tương tác Moment này', 'FORBIDDEN', 403);
        }
        if ($moment->user_id === $request->user()->id) {
            return ApiResponse::error('Không thể tự thả cảm xúc', 'VALIDATION_ERROR', 422);
        }
        $data = $request->validate(['reaction' => ['required', 'in:heart,laugh,wow,sad,like']]);
        $changes = $moment->reactions()->syncWithoutDetaching([$request->user()->id => ['reaction' => $data['reaction'], 'created_at' => now(), 'updated_at' => now()]]);
        if ($changes['attached']) {
            $notifications->create($moment->user_id, $request->user(), 'moment_reaction', 'moment', $moment->id, 'Cảm xúc mới', "{$request->user()->display_name} đã bày tỏ cảm xúc về Khoảnh khắc của bạn", ['reaction' => $data['reaction']], true);
        }

        return ApiResponse::success(['moment_id' => $moment->id, 'reaction' => $data['reaction']], 'Đã thả cảm xúc');
    }
}
