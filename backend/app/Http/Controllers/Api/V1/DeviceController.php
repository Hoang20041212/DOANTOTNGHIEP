<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\DeviceToken;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

class DeviceController extends Controller
{
    public function store(Request $request): JsonResponse
    {
        $data = $request->validate(['token' => ['required', 'string', 'max:4096'], 'platform' => ['required', 'in:android,ios,web'], 'device_name' => ['nullable', 'string', 'max:120']]);
        $hash = hash('sha256', $data['token']);
        $device = DeviceToken::updateOrCreate(['token_hash' => $hash], [...$data, 'token_hash' => $hash, 'user_id' => $request->user()->id, 'last_used_at' => now()]);

        return ApiResponse::success(['id' => $device->id, 'platform' => $device->platform], 'Device registered', $device->wasRecentlyCreated ? 201 : 200);
    }

    public function destroy(Request $request, string $device): Response
    {
        $query = DeviceToken::where('user_id', $request->user()->id);
        if (strlen($device) === 26) {
            $query->whereKey($device);
        } else {
            $query->where('token_hash', hash('sha256', urldecode($device)));
        }
        $query->delete();

        return response()->noContent();
    }
}
