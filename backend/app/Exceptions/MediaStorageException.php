<?php

namespace App\Exceptions;

use Illuminate\Contracts\Debug\ShouldntReport;
use RuntimeException;
use Throwable;

class MediaStorageException extends RuntimeException implements ShouldntReport
{
    public function __construct(
        string $message,
        public readonly string $apiCode,
        public readonly int $httpStatus,
        public readonly string $category,
        ?Throwable $previous = null,
    ) {
        parent::__construct($message, 0, $previous);
    }
}
