<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\UpdateProfileRequest;
use App\Http\Resources\UserProfileResource;
use App\Http\Resources\UserSummaryResource;
use App\Models\PostMedia;
use App\Models\User;
use App\Services\NotificationService;
use App\Services\SocialVisibilityService;
use App\Support\ApiResponse;
use App\Support\CursorMeta;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;

class UserController extends Controller
{
    public function __construct(private readonly SocialVisibilityService $visibility) {}

    public function index(Request $request): JsonResponse
    {
        $query = trim((string) $request->query('q', ''));
        $users = $this->visibility->users($request->user())->whereKeyNot($request->user()->id)
            ->when($query !== '', fn ($builder) => $builder->where(fn ($q) => $q->where('display_name', 'like', "%{$query}%")->orWhere('username', 'like', "%{$query}%")))
            ->orderBy('display_name')->limit(30)->get();

        return ApiResponse::success(UserSummaryResource::collection($users)->resolve($request));
    }

    public function show(Request $request, string $user): JsonResponse
    {
        $username = ltrim($user, '@');
        $user = $this->visibility->users($request->user())
            ->where(fn (Builder $query) => $query->whereKey($user)->orWhere('username', $username))
            ->firstOrFail();
        $viewer = $request->user();
        $isFollowing = ! $viewer->is($user) && $viewer->following()->whereKey($user->id)->exists();
        $user->loadCount([
            'posts as posts_count' => fn (Builder $query) => $query->when(
                ! $viewer->is($user),
                fn (Builder $query) => $query->whereIn(
                    'visibility',
                    $isFollowing ? ['public', 'followers'] : ['public'],
                ),
            ),
            'followers',
            'following',
        ]);
        $user->setAttribute('is_following', $isFollowing);

        return ApiResponse::success((new UserProfileResource($user))->resolve($request));
    }

    public function update(UpdateProfileRequest $request): JsonResponse
    {
        $user = $request->user();
        $data = $request->safe()->except(['avatar_media_id', 'cover_media_id']);
        $mediaIds = collect([
            'avatar_url' => $request->validated('avatar_media_id'),
            'cover_url' => $request->validated('cover_media_id'),
        ])->filter();
        if ($mediaIds->isNotEmpty()) {
            $media = PostMedia::query()->whereIn('id', $mediaIds->values())
                ->where('user_id', $user->id)->where('type', 'image')->where('status', 'temporary')->get()->keyBy('id');
            if ($media->count() !== $mediaIds->count()) {
                return ApiResponse::error('Media hồ sơ không hợp lệ hoặc không thuộc về bạn', 'VALIDATION_ERROR', 422, ['media' => ['Media hồ sơ không hợp lệ.']]);
            }
            foreach ($mediaIds as $field => $id) {
                $data[$field] = $media[$id]->url;
            }
        }
        DB::transaction(function () use ($user, $data, $mediaIds): void {
            $user->update($data);
            if ($mediaIds->isNotEmpty()) {
                PostMedia::query()->whereIn('id', $mediaIds->values())->update(['status' => 'attached_profile']);
            }
        });
        $user->loadCount(['posts', 'followers', 'following'])->setAttribute('is_following', false);

        return ApiResponse::success((new UserProfileResource($user))->resolve($request), 'Cập nhật hồ sơ thành công');
    }

    public function follow(Request $request, User $user, NotificationService $notifications): JsonResponse
    {
        if ($request->user()->is($user)) {
            return ApiResponse::error('Không thể tự theo dõi chính mình', 'VALIDATION_ERROR', 422, ['user' => ['Không thể tự theo dõi chính mình.']]);
        }
        $created = DB::table('follows')->insertOrIgnore(['follower_id' => $request->user()->id, 'following_id' => $user->id, 'created_at' => now()]);
        if ($created) {
            $notifications->create($user, $request->user(), 'follow', 'user', $request->user()->id, 'Người theo dõi mới', "{$request->user()->display_name} đã theo dõi bạn", dedupe: true);
        }

        return ApiResponse::success(['user_id' => $user->id, 'is_following' => true], 'Đã theo dõi', 201);
    }

    public function unfollow(Request $request, User $user): Response
    {
        DB::table('follows')->where('follower_id', $request->user()->id)->where('following_id', $user->id)->delete();

        return response()->noContent();
    }

    public function block(Request $request, User $user): JsonResponse
    {
        if ($request->user()->is($user)) return ApiResponse::error('Không thể chặn chính mình', 'VALIDATION_ERROR', 422);
        DB::transaction(function () use ($request, $user): void {
            DB::table('blocked_users')->insertOrIgnore(['blocker_id' => $request->user()->id, 'blocked_id' => $user->id, 'created_at' => now()]);
            DB::table('follows')->where(fn ($q) => $q->where(['follower_id' => $request->user()->id, 'following_id' => $user->id])->orWhere(['follower_id' => $user->id, 'following_id' => $request->user()->id]))->delete();
        });
        return ApiResponse::success(['user_id' => $user->id, 'is_blocked' => true], 'Đã chặn người dùng');
    }

    public function unblock(Request $request, User $user): Response
    {
        DB::table('blocked_users')->where(['blocker_id' => $request->user()->id, 'blocked_id' => $user->id])->delete();
        return response()->noContent();
    }

    public function followers(Request $request, User $user): JsonResponse
    {
        return $this->paginateUsers($request, $user->followers());
    }

    public function following(Request $request, User $user): JsonResponse
    {
        return $this->paginateUsers($request, $user->following());
    }

    private function paginateUsers(Request $request, mixed $query): JsonResponse
    {
        $paginator = $query->orderBy('users.id')->cursorPaginate(min(max((int) $request->integer('limit', 20), 1), 100));
        $data = UserSummaryResource::collection(collect($paginator->items()))->resolve($request);

        return ApiResponse::success($data, meta: CursorMeta::from($paginator));
    }
}
