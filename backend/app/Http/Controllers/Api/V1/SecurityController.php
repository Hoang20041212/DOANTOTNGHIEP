<?php
namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\User;
use App\Services\AccountChallengeService;
use App\Support\ApiResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\Rules\Password;

class SecurityController extends Controller
{
    public function show(Request $request)
    {
        return ApiResponse::success(['email_verified' => $request->user()->email_verified_at !== null,
            'two_factor' => ['enabled' => false, 'status' => 'groundwork'],
            'sessions' => $request->user()->refreshTokens()->whereNull('revoked_at')->where('expires_at', '>', now())->get()->map(fn ($s) => [
                'id' => $s->family_id, 'device' => $s->device_name ?: 'Unknown device',
                'last_active_at' => $s->last_active_at?->toISOString(),
                'created_at' => ($s->session_created_at ?? $s->created_at)->toISOString(),
                'current' => $s->family_id === $request->attributes->get('access_session')->family_id,
            ])]);
    }

    public function revoke(Request $request, string $session)
    {
        DB::transaction(function () use ($request, $session) {
            User::whereKey($request->user()->id)->lockForUpdate()->firstOrFail();
            $query = $request->user()->refreshTokens()->where('family_id', $session);
            abort_unless((clone $query)->exists(), 404);
            $query->whereNull('revoked_at')->update(['revoked_at' => now()]);
        });
        return response()->noContent();
    }

    public function revokeOthers(Request $request)
    {
        DB::transaction(function () use ($request) {
            User::whereKey($request->user()->id)->lockForUpdate()->firstOrFail();
            $request->user()->refreshTokens()->where('family_id', '!=', $request->attributes->get('access_session')->family_id)
                ->whereNull('revoked_at')->update(['revoked_at' => now()]);
        });
        return response()->noContent();
    }

    public function password(Request $request)
    {
        $data = $request->validate(['current_password' => 'required|string|max:200', 'password' => ['required', 'confirmed', Password::min(8)->letters()->numbers()], 'revoke_others' => 'sometimes|boolean']);
        DB::transaction(function () use ($request, $data) {
            $user = User::whereKey($request->user()->id)->lockForUpdate()->firstOrFail();
            abort_unless(Hash::check($data['current_password'], $user->password), 422);
            $user->update(['password' => $data['password']]);
            DB::table('account_challenges')->where('user_id', $user->id)->where('purpose', 'password_reset')->delete();
            if ($data['revoke_others'] ?? true) {
                $user->refreshTokens()->where('family_id', '!=', $request->attributes->get('access_session')->family_id)->whereNull('revoked_at')->update(['revoked_at' => now()]);
            }
        });
        return response()->noContent();
    }

    public function sendVerification(Request $request, AccountChallengeService $challenges)
    {
        if (! $request->user()->email_verified_at) $challenges->send($request->user(), 'email_verification');
        return response()->noContent();
    }

    public function verify(Request $request, AccountChallengeService $challenges)
    {
        $request->validate(['token' => 'required|string|max:200']);
        DB::transaction(function () use ($request, $challenges) {
            $user = User::whereKey($request->user()->id)->lockForUpdate()->firstOrFail();
            abort_unless($challenges->consume($user, 'email_verification', $request->string('token')->toString()), 422);
            $user->update(['email_verified_at' => now()]);
        });
        return response()->noContent();
    }

    public function close(Request $request)
    {
        $data = $request->validate(['password' => 'required|string|max:200', 'action' => 'required|in:deactivate,delete', 'confirmation' => 'required|string']);
        DB::transaction(function () use ($request, $data) {
            $user = User::whereKey($request->user()->id)->lockForUpdate()->firstOrFail();
            abort_unless(Hash::check($data['password'], $user->password), 422);
            abort_unless($data['confirmation'] === ($data['action'] === 'delete' ? 'DELETE '.$user->username : 'DEACTIVATE'), 422);
            $user->refreshTokens()->whereNull('revoked_at')->update(['revoked_at' => now()]);
            $user->deviceTokens()->delete();
            DB::table('account_challenges')->where('user_id', $user->id)->delete();
            $user->update(['account_status' => $data['action'] === 'delete' ? 'deleted' : 'deactivated']);
            if ($data['action'] === 'delete') {
                $user->update(['display_name' => 'Deleted account', 'email' => 'deleted-'.$user->id.'@invalid.local',
                    'username' => 'deleted_'.$user->id, 'bio' => null, 'location' => null, 'website' => null, 'avatar_url' => null, 'cover_url' => null]);
                DB::table('oauth_identities')->where('user_id', $user->id)->delete();
                $user->delete(); // Preserve order/payment foreign keys and accounting records.
            }
        });
        return response()->noContent();
    }
}
