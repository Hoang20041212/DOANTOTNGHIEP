<?php

namespace App\Http\Requests;

use Illuminate\Validation\Rule;

class UpdateProfileRequest extends ApiFormRequest
{
    public function rules(): array
    {
        return [
            'display_name' => ['sometimes', 'string', 'max:100'],
            'username' => [
                'sometimes',
                'string',
                'min:3',
                'max:30',
                'regex:/^[a-zA-Z0-9._]+$/',
                Rule::unique('users', 'username')->ignore($this->user()?->id),
            ],
            'bio' => ['sometimes', 'nullable', 'string', 'max:500'],
            'location' => ['sometimes', 'nullable', 'string', 'max:120'],
            'website' => ['sometimes', 'nullable', 'url:http,https', 'max:255'],
            'avatar_url' => ['sometimes', 'nullable', 'url:http,https', 'max:2048'],
            'cover_url' => ['sometimes', 'nullable', 'url:http,https', 'max:2048'],
            'avatar_media_id' => ['sometimes', 'nullable', 'string', 'size:26', 'exists:post_media,id'],
            'cover_media_id' => ['sometimes', 'nullable', 'string', 'size:26', 'exists:post_media,id'],
            'is_private' => ['sometimes', 'boolean'],
            'message_privacy' => ['sometimes', Rule::in(['everyone', 'following', 'nobody'])],
            'default_moment_visibility' => ['sometimes', Rule::in(['public', 'followers', 'private'])],
            'show_activity_status' => ['sometimes', 'boolean'],
        ];
    }
}
