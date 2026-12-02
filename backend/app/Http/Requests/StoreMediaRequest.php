<?php

namespace App\Http\Requests;

use Illuminate\Validation\Rule;

class StoreMediaRequest extends ApiFormRequest
{
    public function rules(): array
    {
        $video = $this->input('type') === 'video';

        return [
            'type' => ['required', Rule::in(['image', 'video'])],
            'file' => [
                'required',
                'file',
                $video ? 'extensions:mp4,mov,webm' : 'extensions:jpg,jpeg,png,webp',
                $video ? 'mimetypes:video/mp4,video/quicktime,video/webm' : 'mimetypes:image/jpeg,image/png,image/webp',
                $video ? 'max:512000' : 'max:10240',
            ],
        ];
    }

    public function messages(): array
    {
        $video = $this->input('type') === 'video';

        return [
            'type.required' => 'Vui lòng chọn loại media.',
            'type.in' => 'Loại media chỉ có thể là ảnh hoặc video.',
            'file.required' => $video ? 'Vui lòng chọn video.' : 'Vui lòng chọn ảnh.',
            'file.file' => 'Tệp tải lên không hợp lệ.',
            'file.uploaded' => 'Tệp vượt giới hạn upload của máy chủ. Vui lòng chọn tệp nhỏ hơn.',
            'file.extensions' => $video
                ? 'Video chỉ hỗ trợ MP4, MOV hoặc WebM.'
                : 'Ảnh chỉ hỗ trợ JPG, JPEG, PNG hoặc WebP.',
            'file.mimetypes' => $video
                ? 'Nội dung tệp không phải video MP4, MOV hoặc WebM hợp lệ.'
                : 'Nội dung tệp không phải ảnh JPG, PNG hoặc WebP hợp lệ.',
            'file.max' => $video
                ? 'Video không được lớn hơn 500 MB.'
                : 'Ảnh không được lớn hơn 10 MB.',
        ];
    }
}
