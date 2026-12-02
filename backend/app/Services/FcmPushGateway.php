<?php

namespace App\Services;

use App\Contracts\PushGateway;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use RuntimeException;

class FcmPushGateway implements PushGateway
{
    public function send(array $tokens, string $title, string $body, array $data): array
    {
        if (! config('services.fcm.enabled') || $tokens === []) {
            return ['invalid' => []];
        }
        $credential = $this->credential();
        $accessToken = Cache::remember('fcm.oauth.'.hash('sha256', $credential['client_email']), 3300, fn () => $this->accessToken($credential));
        $invalid = [];
        foreach ($tokens as $token) {
            $response = Http::withToken($accessToken)->timeout(10)->post(
                'https://fcm.googleapis.com/v1/projects/'.rawurlencode($credential['project_id']).'/messages:send',
                ['message' => ['token' => $token, 'notification' => ['title' => $title, 'body' => $body], 'data' => array_map(fn ($value) => (string) $value, $data), 'android' => ['priority' => 'high']]],
            );
            if ($response->successful()) {
                continue;
            }
            $status = (string) data_get($response->json(), 'error.status');
            $details = json_encode(data_get($response->json(), 'error.details', []));
            if (in_array($status, ['NOT_FOUND', 'INVALID_ARGUMENT'], true) || str_contains($details ?: '', 'UNREGISTERED')) {
                $invalid[] = $token;
            } else {
                $response->throw();
            }
        }

        return ['invalid' => $invalid];
    }

    private function credential(): array
    {
        $path = config('services.fcm.service_account');
        if (! $path || ! is_file($path)) {
            throw new RuntimeException('FCM service account is not configured.');
        }
        $value = json_decode((string) file_get_contents($path), true, flags: JSON_THROW_ON_ERROR);
        foreach (['project_id', 'client_email', 'private_key'] as $key) {
            if (empty($value[$key])) {
                throw new RuntimeException("FCM credential is missing {$key}.");
            }
        }

        return $value;
    }

    private function accessToken(array $credential): string
    {
        $now = time();
        $header = $this->base64Url(json_encode(['alg' => 'RS256', 'typ' => 'JWT'], JSON_THROW_ON_ERROR));
        $claims = $this->base64Url(json_encode(['iss' => $credential['client_email'], 'scope' => 'https://www.googleapis.com/auth/firebase.messaging', 'aud' => 'https://oauth2.googleapis.com/token', 'iat' => $now, 'exp' => $now + 3600], JSON_THROW_ON_ERROR));
        if (! openssl_sign("{$header}.{$claims}", $signature, $credential['private_key'], OPENSSL_ALGO_SHA256)) {
            throw new RuntimeException('Unable to sign FCM OAuth assertion.');
        }
        $response = Http::asForm()->timeout(10)->post('https://oauth2.googleapis.com/token', ['grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer', 'assertion' => "{$header}.{$claims}.{$this->base64Url($signature)}"])->throw();

        return (string) $response->json('access_token');
    }

    private function base64Url(string $value): string
    {
        return rtrim(strtr(base64_encode($value), '+/', '-_'), '=');
    }
}
