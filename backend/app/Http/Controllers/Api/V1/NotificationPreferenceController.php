<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\NotificationPreference;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class NotificationPreferenceController extends Controller
{
    public function show(Request $request): JsonResponse
    {
        return ApiResponse::success($this->payload(NotificationPreference::firstOrCreate(['user_id' => $request->user()->id])));
    }

    public function update(Request $request): JsonResponse
    {
        $rules = array_fill_keys(NotificationPreference::EDITABLE, ['sometimes', 'boolean']);
        $preference = NotificationPreference::firstOrCreate(['user_id' => $request->user()->id]);
        $preference->update($request->validate($rules));

        return ApiResponse::success($this->payload($preference->fresh()), 'Đã cập nhật cài đặt thông báo');
    }

    private function payload(NotificationPreference $preference): array
    {
        return [...$preference->only(NotificationPreference::EDITABLE), 'mandatory_system' => true];
    }
}
