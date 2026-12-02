<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class MarkConversationDeliveredRequest extends FormRequest
{
    public function rules(): array
    {
        return ['last_delivered_message_id' => ['required', 'string', 'size:26', 'exists:messages,id']];
    }
}
