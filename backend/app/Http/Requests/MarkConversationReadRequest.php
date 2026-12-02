<?php

namespace App\Http\Requests;

class MarkConversationReadRequest extends ApiFormRequest
{
    public function rules(): array
    {
        return ['last_read_message_id' => ['required', 'string', 'size:26', 'exists:messages,id']];
    }
}
