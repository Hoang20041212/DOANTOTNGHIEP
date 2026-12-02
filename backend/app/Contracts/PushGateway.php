<?php

namespace App\Contracts;

interface PushGateway
{
    /** @return array{invalid: list<string>} */
    public function send(array $tokens, string $title, string $body, array $data): array;
}
