<?php

namespace App\Http\Requests;

use Illuminate\Validation\Rule;

class StoreMessageRequest extends ApiFormRequest
{
    public function rules(): array
    {
        return [
            'type' => ['required', Rule::in(['text', 'image', 'post'])],
            'content' => ['nullable', 'string', 'max:5000', 'required_if:type,text'],
            'media_id' => ['nullable', 'string', 'size:26', 'required_if:type,image', 'exists:post_media,id'],
            'shared_post_id' => ['nullable', 'string', 'size:26', 'required_if:type,post', 'exists:posts,id'],
            'reply_to_message_id' => ['nullable', 'string', 'size:26', 'exists:messages,id'],
        ];
    }
}
