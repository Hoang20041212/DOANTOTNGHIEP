<?php

namespace Tests\Feature;

use App\Contracts\MediaStorage;
use App\Exceptions\MediaStorageException;
use App\Models\Moment;
use App\Models\PostMedia;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use RuntimeException;
use Tests\TestCase;

class MediaMomentApiTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->app->bind(MediaStorage::class, fn () => new class implements MediaStorage
        {
            public function upload(UploadedFile $file, string $type): array
            {
                return [
                    'provider' => 'cloudinary', 'public_id' => 'lume/'.uniqid(),
                    'url' => 'https://res.cloudinary.com/demo/image/upload/sample.jpg',
                    'thumbnail_url' => 'https://res.cloudinary.com/demo/image/upload/sample.jpg',
                    'width' => 100, 'height' => 80, 'duration' => null,
                ];
            }

            public function delete(string $publicId, string $type): void {}
        });
    }

    public function test_authenticated_user_can_upload_valid_image(): void
    {
        $user = User::factory()->create();
        $response = $this->withToken($this->tokenFor($user))->post('/api/v1/media', [
            'type' => 'image', 'file' => UploadedFile::fake()->image('photo.jpg', 100, 80),
        ]);
        $response->assertCreated()->assertJsonPath('data.type', 'image')->assertJsonPath('data.width', 100);
        $this->assertDatabaseHas('post_media', ['id' => $response->json('data.id'), 'user_id' => $user->id, 'status' => 'temporary']);
    }

    public function test_upload_requires_authentication_and_rejects_mime_or_large_file(): void
    {
        $this->post('/api/v1/media', ['type' => 'image', 'file' => UploadedFile::fake()->image('photo.jpg')])->assertUnauthorized();
        $user = User::factory()->create();
        $token = $this->tokenFor($user);
        $this->withToken($token)->post('/api/v1/media', ['type' => 'image', 'file' => UploadedFile::fake()->create('bad.jpg', 10, 'text/plain')])
            ->assertUnprocessable()
            ->assertJsonPath('errors.file.0', 'Nội dung tệp không phải ảnh JPG, PNG hoặc WebP hợp lệ.');
        $this->withToken($token)->post('/api/v1/media', ['type' => 'image', 'file' => UploadedFile::fake()->create('large.jpg', 10241, 'image/jpeg')])
            ->assertUnprocessable()
            ->assertJsonPath('errors.file.0', 'Ảnh không được lớn hơn 10 MB.');
    }

    public function test_video_upload_limit_is_exactly_five_hundred_megabytes(): void
    {
        $user = User::factory()->create();
        $token = $this->tokenFor($user);

        $this->withToken($token)->post('/api/v1/media', [
            'type' => 'video',
            'file' => UploadedFile::fake()->create('allowed.mp4', 512000, 'video/mp4'),
        ])->assertCreated();
        $this->withToken($token)->post('/api/v1/media', [
            'type' => 'video',
            'file' => UploadedFile::fake()->create('too-large.mp4', 512001, 'video/mp4'),
        ])->assertUnprocessable()->assertJsonPath('errors.file.0', 'Video không được lớn hơn 500 MB.');
    }

    public function test_cloudinary_connection_failure_returns_safe_retryable_error(): void
    {
        $this->app->bind(MediaStorage::class, fn () => new class implements MediaStorage
        {
            public function upload(UploadedFile $file, string $type): array
            {
                throw new MediaStorageException(
                    'Dịch vụ lưu trữ media tạm thời không khả dụng. Vui lòng thử lại.',
                    'MEDIA_STORAGE_UNAVAILABLE',
                    503,
                    'connection',
                    new RuntimeException('cURL error 7: raw provider detail'),
                );
            }

            public function delete(string $publicId, string $type): void {}
        });
        $user = User::factory()->create();

        $response = $this->withToken($this->tokenFor($user))->post('/api/v1/media', [
            'type' => 'image', 'file' => UploadedFile::fake()->image('photo.jpg'),
        ]);

        $response->assertServiceUnavailable()
            ->assertJsonPath('code', 'MEDIA_STORAGE_UNAVAILABLE')
            ->assertJsonPath('message', 'Dịch vụ lưu trữ media tạm thời không khả dụng. Vui lòng thử lại.');
        $this->assertStringNotContainsString('cURL error', $response->getContent());
        $this->assertDatabaseCount('post_media', 0);
    }

    public function test_post_can_attach_only_its_owners_temporary_media(): void
    {
        [$owner, $other] = User::factory(2)->create();
        $media = $this->mediaFor($owner);
        $this->withToken($this->tokenFor($other))->postJson('/api/v1/posts', ['content' => '', 'visibility' => 'public', 'media_ids' => [$media->id]])->assertUnprocessable();
        $created = $this->withToken($this->tokenFor($owner))->postJson('/api/v1/posts', ['content' => '', 'visibility' => 'public', 'media_ids' => [$media->id]])->assertCreated();
        $created->assertJsonPath('data.media.0.id', $media->id);
        $this->assertDatabaseHas('post_media', ['id' => $media->id, 'post_id' => $created->json('data.id'), 'status' => 'attached_post']);
    }

    public function test_moments_are_active_owner_deletable_and_expired_are_hidden(): void
    {
        [$owner, $other] = User::factory(2)->create();
        $media = $this->mediaFor($owner);
        $created = $this->withToken($this->tokenFor($owner))->postJson('/api/v1/moments', ['media_id' => $media->id, 'caption' => 'Hello'])->assertCreated();
        $id = $created->json('data.id');
        $created->assertJsonPath('data.media.id', $media->id);
        $this->assertDatabaseHas('moments', ['id' => $id, 'user_id' => $owner->id]);

        Moment::factory()->create(['user_id' => $other->id, 'expires_at' => now()->subMinute()]);
        $list = $this->withToken($this->tokenFor($owner))->getJson('/api/v1/moments')->assertOk();
        $this->assertSame([$id], collect($list->json('data'))->pluck('id')->all());
        $this->withToken($this->tokenFor($other))->deleteJson("/api/v1/moments/{$id}")->assertForbidden();
        $this->withToken($this->tokenFor($owner))->deleteJson("/api/v1/moments/{$id}")->assertNoContent();
        $this->assertDatabaseMissing('moments', ['id' => $id]);
        $this->assertDatabaseHas('post_media', ['id' => $media->id, 'status' => 'orphaned']);
    }

    public function test_moment_privacy_views_and_replies_are_enforced_and_persisted(): void
    {
        [$owner, $viewer, $stranger] = User::factory(3)->create();
        $moment = Moment::factory()->create([
            'user_id' => $owner->id,
            'visibility' => 'friends',
            'view_count' => 0,
        ]);

        DB::table('follows')->insert([
            ['follower_id' => $viewer->id, 'following_id' => $owner->id, 'created_at' => now()],
            ['follower_id' => $owner->id, 'following_id' => $viewer->id, 'created_at' => now()],
        ]);

        $this->withToken($this->tokenFor($stranger))->postJson("/api/v1/moments/{$moment->id}/view")->assertForbidden();
        $this->withToken($this->tokenFor($viewer))->postJson("/api/v1/moments/{$moment->id}/view")->assertOk();
        $this->withToken($this->tokenFor($viewer))->postJson("/api/v1/moments/{$moment->id}/view")->assertOk();
        $this->assertDatabaseCount('moment_views', 1);
        $this->assertSame(1, $moment->fresh()->view_count);

        $this->withToken($this->tokenFor($viewer))->getJson("/api/v1/moments/{$moment->id}/viewers")->assertForbidden();
        $this->withToken($this->tokenFor($owner))->getJson("/api/v1/moments/{$moment->id}/viewers")
            ->assertOk()->assertJsonPath('data.0.id', $viewer->id);

        $first = $this->withToken($this->tokenFor($viewer))->postJson("/api/v1/moments/{$moment->id}/reply", ['content' => 'hello'])
            ->assertCreated()->assertJsonPath('data.message.moment.id', $moment->id);
        $second = $this->withToken($this->tokenFor($viewer))->postJson("/api/v1/moments/{$moment->id}/reply", ['content' => 'again'])
            ->assertCreated();
        $this->assertSame($first->json('data.conversation_id'), $second->json('data.conversation_id'));
        $this->assertDatabaseCount('conversations', 1);
        $this->assertDatabaseHas('messages', ['moment_id' => $moment->id, 'content' => 'hello']);

        $this->withToken($this->tokenFor($owner))->patchJson("/api/v1/moments/{$moment->id}", ['visibility' => 'private'])
            ->assertOk()->assertJsonPath('data.visibility', 'private');
        $this->withToken($this->tokenFor($viewer))->postJson("/api/v1/moments/{$moment->id}/view")->assertForbidden();
    }

    public function test_profile_attaches_owned_avatar_and_cover_media(): void
    {
        $user = User::factory()->create();
        $avatar = $this->mediaFor($user);
        $cover = $this->mediaFor($user);
        $this->withToken($this->tokenFor($user))->patchJson('/api/v1/me', [
            'avatar_media_id' => $avatar->id,
            'cover_media_id' => $cover->id,
        ])->assertOk()->assertJsonPath('data.avatar_url', $avatar->url)->assertJsonPath('data.cover_url', $cover->url);
        $this->assertDatabaseHas('post_media', ['id' => $avatar->id, 'status' => 'attached_profile']);
        $this->assertDatabaseHas('post_media', ['id' => $cover->id, 'status' => 'attached_profile']);
    }

    private function mediaFor(User $user): PostMedia
    {
        return PostMedia::create([
            'user_id' => $user->id, 'type' => 'image', 'provider' => 'cloudinary',
            'public_id' => 'lume/'.uniqid(), 'url' => 'https://res.cloudinary.com/demo/image/upload/sample.jpg',
            'thumbnail_url' => 'https://res.cloudinary.com/demo/image/upload/sample.jpg', 'status' => 'temporary',
        ]);
    }
}
