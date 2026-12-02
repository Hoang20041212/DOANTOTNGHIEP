<?php

namespace App\Http\Requests;

use App\Models\Comment;
use Illuminate\Validation\Validator;

class StoreCommentRequest extends ApiFormRequest
{
    public function rules(): array
    {
        return [
            'content' => ['required', 'string', 'max:2000'],
            'parent_comment_id' => ['nullable', 'string', 'size:26', 'exists:comments,id'],
        ];
    }

    public function after(): array
    {
        return [function (Validator $validator): void {
            $parentId = $this->input('parent_comment_id');
            if (! $parentId) {
                return;
            }

            $parent = Comment::query()->find($parentId);
            $post = $this->route('post');
            if ($parent && ($parent->post_id !== $post->id || $parent->parent_comment_id !== null)) {
                $validator->errors()->add('parent_comment_id', 'Reply chỉ hỗ trợ một cấp trong cùng bài viết.');
            }
        }];
    }
}
