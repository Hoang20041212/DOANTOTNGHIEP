<?php

namespace App\Http\Requests;

use Illuminate\Validation\Rules\Password;

class ResetPasswordRequest extends ApiFormRequest
{
    public function rules(): array
    {
        return ['email' => ['required', 'email'], 'token' => ['required', 'string'], 'password' => ['required', 'confirmed', Password::min(8)]];
    }
}
