<?php

namespace Tests\Feature;

use App\Exceptions\MediaStorageException;
use App\Services\CloudinaryMediaStorage;
use Illuminate\Http\Client\Request;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class CloudinaryMediaStorageTest extends TestCase
{
    protected function setUp(): void
    {
        parent::setUp();

        config()->set('services.cloudinary', [
            'cloud_name' => 'test-cloud',
            'api_key' => 'test-api-key',
            'api_secret' => 'test-api-secret',
            'folder' => 'lume',
            'ca_bundle' => null,
            'connect_timeout' => 2,
            'timeout' => 5,
            'retry_attempts' => 3,
            'retry_delay_ms' => 0,
        ]);
    }

    public function test_signed_upload_uses_expected_endpoint_and_returns_metadata(): void
    {
        Http::fake([
            '*' => Http::response($this->successBody(), 200),
        ]);

        $result = $this->storage()->upload($this->image(), 'image');

        $this->assertSame('lume/media-id', $result['public_id']);
        $this->assertSame('https://res.cloudinary.com/test/image/upload/media-id.png', $result['url']);
        $this->assertSame(320, $result['width']);
        Http::assertSent(function (Request $request): bool {
            $fields = collect($request->data())->keyBy('name');

            return $request->url() === 'https://api.cloudinary.com/v1_1/test-cloud/image/upload'
                && $request->hasFile('file', null, 'photo.png')
                && $fields->get('api_key')['contents'] === 'test-api-key'
                && $fields->get('folder')['contents'] === 'lume'
                && is_string($fields->get('signature')['contents'])
                && strlen($fields->get('signature')['contents']) === 40;
        });
    }

    public function test_transient_connection_failure_retries_with_same_public_id_and_signature(): void
    {
        Log::spy();
        $attemptFields = [];
        $successBody = $this->successBody();
        Http::fake(function (Request $request) use (&$attemptFields, $successBody) {
            $fields = collect($request->data())->keyBy('name');
            $attemptFields[] = [
                'public_id' => $fields->get('public_id')['contents'],
                'signature' => $fields->get('signature')['contents'],
            ];

            if (count($attemptFields) === 1) {
                $failure = Http::failedConnection('cURL error 7: Could not connect to server');

                return $failure($request);
            }

            return Http::response($successBody, 200);
        });

        $result = $this->storage()->upload($this->image(), 'image');

        $this->assertSame('lume/media-id', $result['public_id']);
        Http::assertSentCount(2);
        $this->assertSame($attemptFields[0]['public_id'], $attemptFields[1]['public_id']);
        $this->assertSame($attemptFields[0]['signature'], $attemptFields[1]['signature']);
        Log::shouldHaveReceived('warning')->once()->withArgs(
            fn (string $message, array $context): bool => $context['category'] === 'connection'
                && $context['curl_errno'] === 7
                && $context['retrying'] === true
                && ! array_key_exists('api_secret', $context)
        );
    }

    public function test_signature_error_is_classified_and_not_retried(): void
    {
        Http::fakeSequence()->push([
            'error' => ['message' => 'Invalid Signature supplied'],
        ], 400);

        try {
            $this->storage()->upload($this->image(), 'image');
            $this->fail('Expected MediaStorageException was not thrown.');
        } catch (MediaStorageException $exception) {
            $this->assertSame('signature', $exception->category);
            $this->assertSame('MEDIA_STORAGE_ERROR', $exception->apiCode);
            $this->assertStringNotContainsString('Signature', $exception->getMessage());
        }

        Http::assertSentCount(1);
    }

    public function test_authentication_error_is_classified_and_not_retried(): void
    {
        Http::fakeSequence()->push([
            'error' => ['message' => 'Invalid API key supplied'],
        ], 401);

        try {
            $this->storage()->upload($this->image(), 'image');
            $this->fail('Expected MediaStorageException was not thrown.');
        } catch (MediaStorageException $exception) {
            $this->assertSame('authentication', $exception->category);
            $this->assertSame('MEDIA_STORAGE_ERROR', $exception->apiCode);
            $this->assertStringNotContainsString('API key', $exception->getMessage());
        }

        Http::assertSentCount(1);
    }

    public function test_provider_file_error_is_classified_and_not_retried(): void
    {
        Http::fakeSequence()->push([
            'error' => ['message' => 'Invalid image file'],
        ], 400);

        try {
            $this->storage()->upload($this->image(), 'image');
            $this->fail('Expected MediaStorageException was not thrown.');
        } catch (MediaStorageException $exception) {
            $this->assertSame('file', $exception->category);
            $this->assertSame('MEDIA_FILE_REJECTED', $exception->apiCode);
            $this->assertSame(422, $exception->httpStatus);
        }

        Http::assertSentCount(1);
    }

    #[DataProvider('retryableConnectionFailureProvider')]
    public function test_retryable_connection_errors_are_classified_after_exhaustion(
        string $message,
        string $category,
    ): void {
        Http::fakeSequence()
            ->pushFailedConnection($message)
            ->pushFailedConnection($message)
            ->pushFailedConnection($message);

        try {
            $this->storage()->upload($this->image(), 'image');
            $this->fail('Expected MediaStorageException was not thrown.');
        } catch (MediaStorageException $exception) {
            $this->assertSame($category, $exception->category);
            $this->assertSame('MEDIA_STORAGE_UNAVAILABLE', $exception->apiCode);
            $this->assertStringNotContainsString('cURL', $exception->getMessage());
        }

        Http::assertSentCount(3);
    }

    public function test_tls_failure_is_classified_and_not_retried(): void
    {
        Http::fakeSequence()->pushFailedConnection(
            'cURL error 60: SSL certificate problem: unable to get local issuer certificate'
        );

        try {
            $this->storage()->upload($this->image(), 'image');
            $this->fail('Expected MediaStorageException was not thrown.');
        } catch (MediaStorageException $exception) {
            $this->assertSame('tls', $exception->category);
            $this->assertSame('MEDIA_STORAGE_ERROR', $exception->apiCode);
            $this->assertStringNotContainsString('cURL', $exception->getMessage());
        }

        Http::assertSentCount(1);
    }

    public function test_invalid_success_response_is_rejected_safely(): void
    {
        Http::fakeSequence()->push(['secure_url' => 'https://example.test/image.png'], 200);

        $this->expectException(MediaStorageException::class);
        $this->expectExceptionMessage('Không thể lưu media lúc này. Vui lòng thử lại sau.');

        $this->storage()->upload($this->image(), 'image');
    }

    private function storage(): CloudinaryMediaStorage
    {
        return new CloudinaryMediaStorage;
    }

    private function image(): UploadedFile
    {
        return UploadedFile::fake()->image('photo.png', 320, 240);
    }

    /** @return array<string, mixed> */
    private function successBody(): array
    {
        return [
            'public_id' => 'lume/media-id',
            'secure_url' => 'https://res.cloudinary.com/test/image/upload/media-id.png',
            'width' => 320,
            'height' => 240,
        ];
    }

    /** @return array<string, array{string, string}> */
    public static function retryableConnectionFailureProvider(): array
    {
        return [
            'dns' => ['cURL error 6: Could not resolve host', 'dns'],
            'timeout' => ['cURL error 28: Connection timed out', 'timeout'],
        ];
    }
}
