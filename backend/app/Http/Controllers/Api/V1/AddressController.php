<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Address;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class AddressController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        return ApiResponse::success($request->user()->addresses()->orderByDesc('is_default')->latest()->get());
    }

    public function store(Request $request): JsonResponse
    {
        $address = DB::transaction(fn () => $this->persist($request, new Address));

        return ApiResponse::success($address, status: 201);
    }

    public function update(Request $request, Address $address): JsonResponse
    {
        $this->own($request, $address);

        return ApiResponse::success(DB::transaction(fn () => $this->persist($request, $address)));
    }

    public function destroy(Request $request, Address $address): JsonResponse
    {
        $this->own($request, $address);
        $address->delete();

        return ApiResponse::success(null);
    }

    private function persist(Request $request, Address $address): Address
    {
        $data = $request->validate(['receiver_name' => ['required', 'string', 'max:100'], 'phone' => ['required', 'string', 'regex:/^[0-9+ .-]{8,20}$/'], 'province' => ['required', 'string', 'max:100'], 'district' => ['required', 'string', 'max:100'], 'ward' => ['required', 'string', 'max:100'], 'address_line' => ['required', 'string', 'max:255'], 'is_default' => ['sometimes', 'boolean']]);
        $data['user_id'] = $request->user()->id;
        if (($data['is_default'] ?? false) || ! $request->user()->addresses()->exists()) {
            $request->user()->addresses()->update(['is_default' => false]);
            $data['is_default'] = true;
        }
        $address->fill($data)->save();

        return $address->refresh();
    }

    private function own(Request $request, Address $address): void
    {
        abort_unless($address->user_id === $request->user()->id, 404);
    }
}
