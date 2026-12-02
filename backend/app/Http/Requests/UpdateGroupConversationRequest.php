<?php

namespace App\Http\Requests;

class UpdateGroupConversationRequest extends ApiFormRequest
{
    public function rules(): array
    {
        return [
            'name' => ['sometimes', 'required', 'string', 'min:2', 'max:80'],
            'description' => ['sometimes', 'nullable', 'string', 'max:500'],
            'media_id' => ['sometimes', 'nullable', 'string', 'size:26', 'exists:post_media,id'],
            'avatar_url' => ['sometimes', 'nullable', 'url', 'max:2048'],
        ];
    }
}
