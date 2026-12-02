<?php

namespace App\Http\Requests;

use Illuminate\Validation\Rule;

class UpdateGroupMembersRequest extends ApiFormRequest
{
    public function rules(): array
    {
        return [
            'user_ids' => ['required', 'array', 'min:1', 'max:49'],
            'user_ids.*' => ['required', 'string', 'size:26', 'distinct', 'exists:users,id', Rule::notIn([$this->user()->id])],
        ];
    }
}
