<?php

namespace App\Http\Requests;

use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

class StoreGroupConversationRequest extends ApiFormRequest
{
    public function rules(): array
    {
        return [
            'name' => ['required', 'string', 'min:2', 'max:80'],
            'member_ids' => ['required', 'array', 'min:2', 'max:49'],
            'member_ids.*' => ['required', 'string', 'size:26', 'distinct', 'exists:users,id', Rule::notIn([$this->user()->id])],
            'description' => ['nullable', 'string', 'max:500'],
            'media_id' => ['nullable', 'string', 'size:26', 'exists:post_media,id'],
        ];
    }

    public function after(): array
    {
        return [function (Validator $validator): void {
            if (count(array_unique($this->input('member_ids', []))) < 2) {
                $validator->errors()->add('member_ids', 'Group requires at least two other members.');
            }
        }];
    }
}
