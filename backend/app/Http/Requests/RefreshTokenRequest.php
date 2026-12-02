<?php

namespace App\Http\Requests;

class RefreshTokenRequest extends ApiFormRequest
{
    public function rules(): array
    {
        return ['refresh_token' => ['required', 'string', 'min:40']];
    }
}
