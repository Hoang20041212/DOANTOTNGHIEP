<?php

namespace App\Support;

use Illuminate\Pagination\CursorPaginator;

class CursorMeta
{
    /** @return array<string, mixed> */
    public static function from(CursorPaginator $paginator): array
    {
        return ['next_cursor' => $paginator->nextCursor()?->encode(), 'has_more' => $paginator->hasMorePages()];
    }
}
