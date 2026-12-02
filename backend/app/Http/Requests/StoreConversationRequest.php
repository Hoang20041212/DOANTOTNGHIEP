<?php

namespace App\Http\Requests;

use Illuminate\Validation\Rule;

class StoreConversationRequest extends ApiFormRequest
{
    public function rules(): array
    {
        return ['type' => ['required', Rule::in(['direct'])], 'member_ids' => ['required', 'array', 'size:1'], 'member_ids.0' => ['required', 'string', 'size:26', 'exists:users,id', Rule::notIn([$this->user()->id])]];
    }
}
