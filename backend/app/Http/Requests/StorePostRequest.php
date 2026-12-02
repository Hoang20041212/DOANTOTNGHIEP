<?php

namespace App\Http\Requests;

use Illuminate\Validation\Rule;

class StorePostRequest extends ApiFormRequest
{
    public function rules(): array
    {
        return [
            'content' => ['nullable', 'string', 'max:5000', 'required_without:media_ids'],
            'visibility' => ['required', Rule::in(['public', 'followers', 'private'])],
            'media_ids' => ['sometimes', 'array', 'max:10'],
            'media_ids.*' => ['string', 'size:26', 'distinct', 'exists:post_media,id'],
        ];
    }
}
