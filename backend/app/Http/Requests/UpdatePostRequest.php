<?php

namespace App\Http\Requests;

use Illuminate\Validation\Rule;

class UpdatePostRequest extends ApiFormRequest
{
    public function rules(): array
    {
        return [
            'content' => ['sometimes', 'nullable', 'string', 'max:5000'],
            'visibility' => ['sometimes', Rule::in(['public', 'followers', 'private'])],
        ];
    }
}
