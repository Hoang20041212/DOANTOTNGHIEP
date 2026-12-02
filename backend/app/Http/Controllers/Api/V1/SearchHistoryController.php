<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\SearchHistory;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Str;

class SearchHistoryController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $items = $request->user()->searchHistories()->latest('last_searched_at')->limit(30)->get()
            ->map(fn (SearchHistory $history) => $this->item($history));

        return ApiResponse::success($items);
    }

    public function store(Request $request): JsonResponse
    {
        $validated = $request->validate(['query' => ['required', 'string', 'max:100'], 'search_type' => ['nullable', 'in:all,users,posts,products,shops,hashtags']]);
        $query = trim($validated['query']);
        $history = SearchHistory::updateOrCreate(
            ['user_id' => $request->user()->id, 'normalized_query' => Str::lower($query), 'search_type' => $validated['search_type'] ?? 'all'],
            ['query' => $query, 'last_searched_at' => now()],
        );

        return ApiResponse::success($this->item($history), 'Đã lưu tìm kiếm', 201);
    }

    public function destroy(Request $request, SearchHistory $history): Response|JsonResponse
    {
        if ($history->user_id !== $request->user()->id) {
            return ApiResponse::error('Bạn không có quyền xóa mục này', 'FORBIDDEN', 403);
        }
        $history->delete();

        return response()->noContent();
    }

    public function clear(Request $request): Response
    {
        $request->user()->searchHistories()->delete();

        return response()->noContent();
    }

    private function item(SearchHistory $history): array
    {
        return ['id' => $history->id, 'query' => $history->query, 'search_type' => $history->search_type, 'last_searched_at' => $history->last_searched_at?->toISOString()];
    }
}
