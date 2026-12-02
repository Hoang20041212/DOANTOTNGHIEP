<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Comment;
use App\Models\Moment;
use App\Models\Post;
use App\Models\Product;
use App\Models\Report;
use App\Models\User;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ReportController extends Controller
{
    public function store(Request $request): JsonResponse
    {
        $data = $request->validate(['target_type' => ['required', 'in:post,comment,moment,user,product'], 'target_id' => ['required', 'string', 'size:26'], 'reason' => ['required', 'in:spam,harassment,hate,violence,sexual,scam,misinformation,copyright,other'], 'description' => ['nullable', 'string', 'max:2000']]);
        $model = match ($data['target_type']) { 'post' => Post::class, 'comment' => Comment::class, 'moment' => Moment::class, 'user' => User::class, 'product' => Product::class };
        $target = $model::query()->findOrFail($data['target_id']);
        $ownerId = $target instanceof User ? $target->id : ($target->author_id ?? $target->user_id ?? $target->shop?->owner_user_id);
        if ($ownerId === $request->user()->id) return ApiResponse::error('Bạn không thể báo cáo nội dung của chính mình', 'VALIDATION_ERROR', 422);
        $report = Report::firstOrCreate(['reporter_id' => $request->user()->id, 'target_type' => $data['target_type'], 'target_id' => $data['target_id']], ['reason' => $data['reason'], 'description' => $data['description'] ?? null, 'status' => 'pending']);
        return ApiResponse::success(['id' => $report->id, 'status' => $report->status], 'Đã gửi báo cáo', $report->wasRecentlyCreated ? 201 : 200);
    }
}
