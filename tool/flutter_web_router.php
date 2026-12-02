<?php

$webRoot = rtrim($_SERVER['DOCUMENT_ROOT'] ?? '', '/\\');
if ($webRoot === '') {
    $webRoot = dirname(__DIR__).DIRECTORY_SEPARATOR.'build'.DIRECTORY_SEPARATOR.'web-fast';
}
$requestPath = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH) ?: '/';
$requestedFile = $webRoot.str_replace('/', DIRECTORY_SEPARATOR, $requestPath);

if ($requestPath !== '/' && is_file($requestedFile)) {
    return false;
}

header('Content-Type: text/html; charset=UTF-8');
readfile($webRoot.DIRECTORY_SEPARATOR.'index.html');
