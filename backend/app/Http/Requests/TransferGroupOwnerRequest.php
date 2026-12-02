<?php

namespace App\Http\Requests;

class TransferGroupOwnerRequest extends ApiFormRequest
{
    public function rules(): array
    {
        return ['user_id' => ['required', 'string', 'size:26', 'exists:users,id']];
    }
}
