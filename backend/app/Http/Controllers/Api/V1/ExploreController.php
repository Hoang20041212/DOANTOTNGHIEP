<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\User;
use App\Services\ExploreService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ExploreController extends Controller
{
    public function __construct(private readonly ExploreService $service) {}

    public function index(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'category' => ['nullable', 'in:for_you,trending,technology,travel,photography,entertainment,lifestyle,video,shop'],
            'cursor' => ['nullable', 'string', 'max:100'], 'limit' => ['nullable', 'integer', 'min:1', 'max:30'],
        ]);
        $limit = (int) ($validated['limit'] ?? 20);
        $page = $this->service->explore($request, $validated['category'] ?? 'for_you', $limit, $this->service->decodeCursor($validated['cursor'] ?? null));

        return ApiResponse::success([
            'trending_topics' => $this->service->trending($request),
            'suggested_creators' => $this->service->suggestedCreators($request),
            'content' => $page['content'],
        ], meta: ['next_cursor' => $page['next_cursor'], 'has_more' => $page['has_more'], 'ranking' => 'Explore Ranking v1 - heuristic']);
    }

    public function trending(Request $request): JsonResponse
    {
        $validated = $request->validate(['limit' => ['nullable', 'integer', 'min:1', 'max:30']]);

        return ApiResponse::success($this->service->trending($request, (int) ($validated['limit'] ?? 10)));
    }

    public function search(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'q' => ['required', 'string', 'min:1', 'max:100'], 'type' => ['nullable', 'in:all,users,posts,products,shops,hashtags'],
            'cursor' => ['nullable', 'string', 'max:100'], 'limit' => ['nullable', 'integer', 'min:1', 'max:50'],
        ]);
        $result = $this->service->search($request, trim($validated['q']), $validated['type'] ?? 'all', (int) ($validated['limit'] ?? 20));

        return ApiResponse::success($result['data'], meta: $result['meta']);
    }

    public function mentionSuggestions(Request $request): JsonResponse
    {
        $validated = $request->validate(['q' => ['nullable', 'string', 'max:30'], 'limit' => ['nullable', 'integer', 'min:1', 'max:20']]);

        return ApiResponse::success($this->service->mentionSuggestions($request, trim($validated['q'] ?? ''), (int) ($validated['limit'] ?? 10)));
    }

    public function dismissSuggestion(Request $request, User $user): JsonResponse
    {
        if ($user->is($request->user())) {
            return ApiResponse::error('Không thể ẩn chính bạn', 'VALIDATION_ERROR', 422);
        }
        $this->service->dismissSuggestion($request->user(), $user);

        return ApiResponse::success(['user_id' => $user->id], 'Đã ẩn gợi ý');
    }
}
