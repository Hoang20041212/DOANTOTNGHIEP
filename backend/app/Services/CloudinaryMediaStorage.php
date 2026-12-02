<?php

namespace App\Services;

use App\Contracts\MediaStorage;
use App\Exceptions\MediaStorageException;
use Closure;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\PendingRequest;
use Illuminate\Http\Client\Response;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;
use Throwable;

class CloudinaryMediaStorage implements MediaStorage
{
    public function upload(UploadedFile $file, string $type): array
    {
        $this->assertResourceType($type);
        $config = $this->configuration();
        $params = [
            'folder' => $config['folder'],
            'public_id' => (string) Str::ulid(),
            'timestamp' => now()->timestamp,
        ];
        $payload = [
            ...$params,
            'api_key' => $config['api_key'],
            'signature' => $this->signature($params, $config['api_secret']),
        ];
        $endpoint = $this->endpoint($config['cloud_name'], $type, 'upload');
        $context = [
            'provider' => 'cloudinary',
            'operation' => 'upload',
            'cloud_name' => $config['cloud_name'],
            'resource_type' => $type,
            'file_size' => $file->getSize(),
            'mime_type' => $file->getMimeType(),
        ];

        $response = $this->sendWithRetry(
            function () use ($config, $endpoint, $file, $payload): Response {
                $stream = fopen($file->getRealPath(), 'rb');
                if ($stream === false) {
                    throw new MediaStorageException(
                        'Không thể đọc tệp media. Vui lòng chọn lại tệp.',
                        'MEDIA_FILE_INVALID',
                        422,
                        'file',
                    );
                }

                try {
                    return $this->request($config)
                        ->attach('file', $stream, $file->getClientOriginalName())
                        ->post($endpoint, $payload);
                } finally {
                    if (is_resource($stream)) {
                        fclose($stream);
                    }
                }
            },
            $config,
            $context,
        );

        $body = $response->json();
        $url = is_array($body) ? ($body['secure_url'] ?? null) : null;
        $publicId = is_array($body) ? ($body['public_id'] ?? null) : null;
        if (! is_string($url) || $url === '' || ! is_string($publicId) || $publicId === '') {
            $this->logFailure($context + [
                'category' => 'invalid_response',
                'attempt' => 1,
                'max_attempts' => 1,
                'retrying' => false,
                'http_status' => $response->status(),
                'provider_request_id' => $response->header('x-request-id'),
            ]);

            throw $this->publicException('invalid_response');
        }

        return [
            'provider' => 'cloudinary',
            'public_id' => $publicId,
            'url' => $url,
            'thumbnail_url' => $type === 'video' ? $this->videoThumbnail($url) : $url,
            'width' => isset($body['width']) ? (int) $body['width'] : null,
            'height' => isset($body['height']) ? (int) $body['height'] : null,
            'duration' => isset($body['duration']) ? (float) $body['duration'] : null,
        ];
    }

    public function delete(string $publicId, string $type): void
    {
        $this->assertResourceType($type);
        $config = $this->configuration();
        $timestamp = now()->timestamp;
        $params = ['public_id' => $publicId, 'timestamp' => $timestamp];
        $endpoint = $this->endpoint($config['cloud_name'], $type, 'destroy');

        $this->sendWithRetry(
            fn (): Response => $this->request($config)->asForm()->post($endpoint, [
                ...$params,
                'api_key' => $config['api_key'],
                'signature' => $this->signature($params, $config['api_secret']),
            ]),
            $config,
            [
                'provider' => 'cloudinary',
                'operation' => 'destroy',
                'cloud_name' => $config['cloud_name'],
                'resource_type' => $type,
            ],
        );
    }

    /**
     * @param  array{cloud_name:string,api_key:string,api_secret:string,folder:string,ca_bundle:?string,connect_timeout:int,timeout:int,retry_attempts:int,retry_delay_ms:int}  $config
     * @param  array<string, mixed>  $context
     */
    private function sendWithRetry(Closure $send, array $config, array $context): Response
    {
        $maxAttempts = $config['retry_attempts'];

        for ($attempt = 1; $attempt <= $maxAttempts; $attempt++) {
            try {
                $response = $send();
            } catch (ConnectionException $exception) {
                $curl = $this->curlDetails($exception);
                $category = $this->connectionCategory($curl['errno']);
                $retrying = $attempt < $maxAttempts && $category !== 'tls';
                $this->logFailure($context + [
                    'category' => $category,
                    'attempt' => $attempt,
                    'max_attempts' => $maxAttempts,
                    'retrying' => $retrying,
                    'curl_errno' => $curl['errno'],
                    'network_error' => $this->sanitize($exception->getMessage()),
                ]);

                if ($retrying) {
                    $this->backoff($config['retry_delay_ms'], $attempt);

                    continue;
                }

                throw $this->publicException($category, $exception);
            }

            if ($response->successful()) {
                return $response;
            }

            $providerMessage = $this->providerMessage($response);
            $category = $this->responseCategory($response->status(), $providerMessage);
            $retrying = $attempt < $maxAttempts && $this->isRetryableStatus($response->status());
            $this->logFailure($context + [
                'category' => $category,
                'attempt' => $attempt,
                'max_attempts' => $maxAttempts,
                'retrying' => $retrying,
                'http_status' => $response->status(),
                'provider_error' => $this->sanitize($providerMessage),
                'provider_request_id' => $response->header('x-request-id'),
            ]);

            if ($retrying) {
                $this->backoff($config['retry_delay_ms'], $attempt);

                continue;
            }

            throw $this->publicException($category);
        }

        throw $this->publicException('internal');
    }

    /**
     * @param  array{cloud_name:string,api_key:string,api_secret:string,folder:string,ca_bundle:?string,connect_timeout:int,timeout:int,retry_attempts:int,retry_delay_ms:int}  $config
     */
    private function request(array $config): PendingRequest
    {
        $request = Http::acceptJson()
            ->connectTimeout($config['connect_timeout'])
            ->timeout($config['timeout']);

        return $config['ca_bundle']
            ? $request->withOptions(['verify' => $config['ca_bundle']])
            : $request;
    }

    /**
     * @return array{cloud_name:string,api_key:string,api_secret:string,folder:string,ca_bundle:?string,connect_timeout:int,timeout:int,retry_attempts:int,retry_delay_ms:int}
     */
    private function configuration(): array
    {
        $config = config('services.cloudinary', []);
        foreach (['cloud_name', 'api_key', 'api_secret'] as $key) {
            if (! is_string($config[$key] ?? null) || trim($config[$key]) === '') {
                Log::error('Cloudinary configuration is invalid', [
                    'provider' => 'cloudinary',
                    'category' => 'configuration',
                    'config_key' => $key,
                ]);

                throw $this->publicException('configuration');
            }
        }

        $cloudName = trim($config['cloud_name']);
        $folder = trim((string) ($config['folder'] ?? 'lume'));
        if (! preg_match('/^[A-Za-z0-9_-]+$/', $cloudName) || ! preg_match('/^[A-Za-z0-9_\/-]+$/', $folder)) {
            Log::error('Cloudinary configuration is invalid', [
                'provider' => 'cloudinary',
                'category' => 'configuration',
                'config_key' => 'cloud_name_or_folder',
            ]);

            throw $this->publicException('configuration');
        }

        $caBundle = trim((string) ($config['ca_bundle'] ?? ''));
        if ($caBundle !== '' && ! is_readable($caBundle)) {
            Log::error('Cloudinary CA bundle is not readable', [
                'provider' => 'cloudinary',
                'category' => 'tls',
            ]);

            throw $this->publicException('tls');
        }

        return [
            'cloud_name' => $cloudName,
            'api_key' => trim($config['api_key']),
            'api_secret' => trim($config['api_secret']),
            'folder' => $folder,
            'ca_bundle' => $caBundle === '' ? null : $caBundle,
            'connect_timeout' => max(1, (int) ($config['connect_timeout'] ?? 10)),
            'timeout' => max(1, (int) ($config['timeout'] ?? 110)),
            'retry_attempts' => max(1, (int) ($config['retry_attempts'] ?? 3)),
            'retry_delay_ms' => max(0, (int) ($config['retry_delay_ms'] ?? 300)),
        ];
    }

    private function assertResourceType(string $type): void
    {
        if (! in_array($type, ['image', 'video'], true)) {
            Log::error('Cloudinary resource type is invalid', [
                'provider' => 'cloudinary',
                'category' => 'configuration',
                'resource_type' => $type,
            ]);

            throw $this->publicException('configuration');
        }
    }

    private function endpoint(string $cloudName, string $type, string $action): string
    {
        return "https://api.cloudinary.com/v1_1/{$cloudName}/{$type}/{$action}";
    }

    /** @return array{errno:?int} */
    private function curlDetails(Throwable $exception): array
    {
        $current = $exception;
        do {
            if (method_exists($current, 'getHandlerContext')) {
                $context = $current->getHandlerContext();
                if (isset($context['errno'])) {
                    return ['errno' => (int) $context['errno']];
                }
            }
            $current = $current->getPrevious();
        } while ($current instanceof Throwable);

        if (preg_match('/cURL error\s+(\d+)/i', $exception->getMessage(), $matches)) {
            return ['errno' => (int) $matches[1]];
        }

        return ['errno' => null];
    }

    private function connectionCategory(?int $errno): string
    {
        return match (true) {
            in_array($errno, [5, 6], true) => 'dns',
            $errno === 7 => 'connection',
            $errno === 28 => 'timeout',
            in_array($errno, [35, 51, 53, 58, 59, 60, 64, 66, 77, 80, 82, 83, 90, 91], true) => 'tls',
            default => 'network',
        };
    }

    private function responseCategory(int $status, ?string $message): string
    {
        $normalized = Str::lower($message ?? '');

        return match (true) {
            str_contains($normalized, 'signature') => 'signature',
            in_array($status, [401, 403], true) => 'authentication',
            in_array($status, [420, 429], true) => 'rate_limit',
            $status >= 500 => 'provider_server',
            $status === 400 && Str::contains($normalized, ['file', 'image', 'video', 'format', 'resource']) => 'file',
            default => 'bad_request',
        };
    }

    private function isRetryableStatus(int $status): bool
    {
        return in_array($status, [408, 420, 425, 429, 500, 502, 503, 504], true);
    }

    private function providerMessage(Response $response): ?string
    {
        $message = $response->json('error.message');
        if (is_string($message) && $message !== '') {
            return $message;
        }

        $body = trim($response->body());

        return $body === '' ? null : $body;
    }

    private function sanitize(?string $message): ?string
    {
        if ($message === null || $message === '') {
            return null;
        }

        foreach (['api_key', 'api_secret'] as $key) {
            $value = (string) config("services.cloudinary.{$key}");
            if ($value !== '') {
                $message = str_replace($value, '[redacted]', $message);
            }
        }

        $message = preg_replace(
            '/\b(api[_ -]?key|api[_ -]?secret|signature)\b\s*[:=]\s*[^,\s&]+/i',
            '$1=[redacted]',
            $message,
        ) ?? $message;

        return Str::limit($message, 500, '...');
    }

    /** @param array<string, mixed> $context */
    private function logFailure(array $context): void
    {
        if (($context['retrying'] ?? false) === true) {
            Log::warning('Cloudinary media operation failed; retrying', $context);

            return;
        }

        Log::error('Cloudinary media operation failed', $context);
    }

    private function backoff(int $baseDelayMs, int $attempt): void
    {
        if ($baseDelayMs <= 0) {
            return;
        }

        $delayMs = min(5000, $baseDelayMs * (2 ** ($attempt - 1)));
        usleep($delayMs * 1000);
    }

    private function publicException(string $category, ?Throwable $previous = null): MediaStorageException
    {
        return match ($category) {
            'dns', 'connection', 'timeout', 'network', 'rate_limit', 'provider_server' => new MediaStorageException(
                'Dịch vụ lưu trữ media tạm thời không khả dụng. Vui lòng thử lại.',
                'MEDIA_STORAGE_UNAVAILABLE',
                503,
                $category,
                $previous,
            ),
            'file' => new MediaStorageException(
                'Dịch vụ lưu trữ không chấp nhận tệp này. Vui lòng chọn tệp khác.',
                'MEDIA_FILE_REJECTED',
                422,
                $category,
                $previous,
            ),
            default => new MediaStorageException(
                'Không thể lưu media lúc này. Vui lòng thử lại sau.',
                'MEDIA_STORAGE_ERROR',
                502,
                $category,
                $previous,
            ),
        };
    }

    private function signature(array $params, string $secret): string
    {
        ksort($params);

        return sha1(collect($params)->map(fn ($value, $key) => "{$key}={$value}")->implode('&').$secret);
    }

    private function videoThumbnail(string $url): string
    {
        return preg_replace('/\.[^.\/]+$/', '.jpg', $url) ?? $url;
    }
}
