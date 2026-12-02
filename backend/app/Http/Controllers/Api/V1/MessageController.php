<?php

namespace App\Http\Controllers\Api\V1;

use App\Events\MessageDeleted;
use App\Events\MessageReactionUpdated;
use App\Http\Controllers\Controller;
use App\Http\Requests\StoreReactionRequest;
use App\Http\Resources\MessageResource;
use App\Models\Message;
use App\Models\MessageReaction;
use App\Support\ApiResponse;
use App\Support\BroadcastsSafely;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

class MessageController extends Controller
{
    use BroadcastsSafely;

    public function destroy(Request $request, Message $message): Response
    {
        Gate::authorize('delete', $message);
        $conversationId = $message->conversation_id;
        $message->delete();
        $this->broadcastSafely(new MessageDeleted($conversationId, $message->id));

        return response()->noContent();
    }

    public function react(StoreReactionRequest $request, Message $message): JsonResponse
    {
        Gate::authorize('react', $message);
        DB::transaction(function () use ($request, $message): void {
            MessageReaction::query()->where(['message_id' => $message->id, 'user_id' => $request->user()->id])->delete();
            MessageReaction::create(['message_id' => $message->id, 'user_id' => $request->user()->id, 'reaction' => $request->validated('reaction'), 'created_at' => now()]);
        });
        $message->load(['sender', 'media', 'reactions', 'replyTo.sender']);
        $this->broadcastSafely(new MessageReactionUpdated($message));

        return ApiResponse::success((new MessageResource($message))->resolve($request), 'Reaction updated', 201);
    }

    public function unreact(Request $request, Message $message, string $reaction): Response
    {
        Gate::authorize('react', $message);
        abort_unless(in_array($reaction, ['heart', 'like', 'laugh', 'wow'], true), 404);
        MessageReaction::query()->where(['message_id' => $message->id, 'user_id' => $request->user()->id, 'reaction' => $reaction])->delete();
        $message->load(['sender', 'media', 'reactions', 'replyTo.sender']);
        $this->broadcastSafely(new MessageReactionUpdated($message));

        return response()->noContent();
    }
}
