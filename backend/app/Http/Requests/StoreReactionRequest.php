<?php

namespace App\Http\Requests;

use Illuminate\Validation\Rule;

class StoreReactionRequest extends ApiFormRequest
{
    public function rules(): array
    {
        return ['reaction' => ['required', Rule::in(['heart', 'like', 'laugh', 'wow'])]];
    }
}
