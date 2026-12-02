<?php

namespace App\Http\Controllers\Api\V1;

use App\Contracts\MediaStorage;
use App\Http\Controllers\Controller;
use App\Http\Requests\StoreMediaRequest;
use App\Http\Resources\MediaResource;
use App\Models\PostMedia;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;

class MediaController extends Controller
{
    public function __construct(private MediaStorage $storage) {}

    public function store(StoreMediaRequest $request): JsonResponse
    {
        $file = $request->file('file');
        $type = $request->validated('type');
        $uploaded = $this->storage->upload($file, $type);
        $media = PostMedia::create([
            ...$uploaded,
            'user_id' => $request->user()->id,
            'type' => $type,
            'mime_type' => $file->getMimeType(),
            'size' => $file->getSize(),
            'status' => 'temporary',
        ]);

        return ApiResponse::success((new MediaResource($media))->resolve($request), 'Upload media thành công', 201);
    }
}
