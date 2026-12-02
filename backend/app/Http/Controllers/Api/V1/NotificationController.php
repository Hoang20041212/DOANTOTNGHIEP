<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\NotificationResource;
use App\Models\Notification;
use App\Support\ApiResponse;
use App\Support\CursorMeta;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class NotificationController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $request->validate([
            'filter' => ['nullable', 'in:all,unread'],
            'category' => ['nullable', 'in:social_interactions,followers,comments_replies,messages,moments,orders_shopping,mandatory_system'],
            'limit' => ['nullable', 'integer', 'min:1', 'max:100'],
        ]);
        $paginator = Notification::query()->where('user_id', $request->user()->id)->with('actor')
            ->when($request->query('filter') === 'unread', fn ($query) => $query->where('is_read', false))
            ->when($request->query('category'), fn ($query, $category) => $query->where('category', $category))
            ->orderByDesc('created_at')->orderByDesc('id')->cursorPaginate(min(max($request->integer('limit', 20), 1), 100));

        return ApiResponse::success(NotificationResource::collection(collect($paginator->items()))->resolve($request), meta: [
            ...CursorMeta::from($paginator), 'unread_count' => $this->unreadTotal($request),
        ]);
    }

    public function read(Request $request, string $notification): JsonResponse
    {
        $item = Notification::where('user_id', $request->user()->id)->findOrFail($notification);
        if (! $item->is_read) {
            $item->update(['is_read' => true, 'read_at' => now()]);
        }

        return ApiResponse::success((new NotificationResource($item->load('actor')))->resolve($request), meta: ['unread_count' => $this->unreadTotal($request)]);
    }

    public function readAll(Request $request): JsonResponse
    {
        Notification::where('user_id', $request->user()->id)->where('is_read', false)->update(['is_read' => true, 'read_at' => now()]);

        return ApiResponse::success(['unread_count' => 0]);
    }

    public function unread(Request $request, string $notification): JsonResponse
    {
        $item = Notification::where('user_id', $request->user()->id)->findOrFail($notification);
        if ($item->is_read) {
            $item->update(['is_read' => false, 'read_at' => null]);
        }

        return ApiResponse::success((new NotificationResource($item->load('actor')))->resolve($request), meta: ['unread_count' => $this->unreadTotal($request)]);
    }

    public function unreadCount(Request $request): JsonResponse
    {
        return ApiResponse::success(['unread_count' => $this->unreadTotal($request)]);
    }

    private function unreadTotal(Request $request): int
    {
        return Notification::where('user_id', $request->user()->id)->where('is_read', false)->count();
    }
}
