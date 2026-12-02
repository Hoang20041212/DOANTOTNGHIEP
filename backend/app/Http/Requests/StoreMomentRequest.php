<?php

namespace App\Http\Requests;

use Illuminate\Validation\Rule;

class StoreMomentRequest extends ApiFormRequest
{
    public function rules(): array
    {
        return [
            'media_id' => ['required', 'string', 'size:26', 'exists:post_media,id'],
            'caption' => ['sometimes', 'nullable', 'string', 'max:500'],
            'visibility' => ['sometimes', Rule::in(['public', 'followers', 'friends', 'private'])],
        ];
    }
}
