<?php
namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\AuthUserResource;
use App\Models\User;
use App\Services\TokenService;
use App\Support\ApiResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;

class OAuthController extends Controller
{
    private function settings(string $provider): array
    {
        abort_unless(in_array($provider, ['google', 'facebook'], true), 404);
        return config('oauth.'.$provider);
    }

    public function start(Request $request, string $provider)
    {
        $c = $this->settings($provider);
        if (! $c['client_id'] || ! $c['client_secret'] || ! $c['redirect_uri'] || ($provider === 'facebook' && ! $c['version'])) {
            return ApiResponse::error('OAuth credentials are not configured', 'PENDING_EXTERNAL_CREDENTIALS', 503);
        }
        $state = Str::random(64);
        $ticket = Str::random(64);
        $verifier = Str::random(80);
        Cache::put('oauth:state:'.hash('sha256', $state), ['provider' => $provider, 'ticket' => hash('sha256', $ticket), 'verifier' => $verifier], now()->addMinutes(5));
        $params = ['client_id' => $c['client_id'], 'redirect_uri' => $c['redirect_uri'], 'response_type' => 'code', 'state' => $state,
            'scope' => $provider === 'google' ? 'openid email profile' : 'email,public_profile'];
        if ($provider === 'google') {
            $params['code_challenge'] = rtrim(strtr(base64_encode(hash('sha256', $verifier, true)), '+/', '-_'), '=');
            $params['code_challenge_method'] = 'S256';
        }
        $base = $provider === 'google' ? 'https://accounts.google.com/o/oauth2/v2/auth' : 'https://www.facebook.com/'.$c['version'].'/dialog/oauth';
        return ApiResponse::success(['authorization_url' => $base.'?'.http_build_query($params), 'ticket' => $ticket]);
    }

    public function callback(Request $request, string $provider)
    {
        $c = $this->settings($provider);
        $request->validate(['state' => 'required|string|size:64', 'code' => 'nullable|string|max:4096', 'error' => 'nullable|string|max:200']);
        $key = 'oauth:state:'.hash('sha256', $request->string('state')->toString());
        $state = Cache::lock($key.':lock', 15)->block(3, fn () => Cache::pull($key));
        abort_unless($state && $state['provider'] === $provider, 422);
        $resultKey = 'oauth:result:'.$state['ticket'];
        if ($request->filled('error') || ! $request->filled('code')) {
            Cache::put($resultKey, ['error' => 'OAUTH_CANCELLED'], now()->addMinutes(5));
            return response('Login cancelled. Return to Lume.', 400)->header('Cache-Control', 'no-store');
        }
        try {
            $base = 'https://graph.facebook.com/'.($c['version'] ?? '');
            $endpoint = $provider === 'google' ? 'https://oauth2.googleapis.com/token' : $base.'/oauth/access_token';
            $payload = ['client_id' => $c['client_id'], 'client_secret' => $c['client_secret'], 'redirect_uri' => $c['redirect_uri'], 'code' => $request->input('code'), 'grant_type' => 'authorization_code'];
            if ($provider === 'google') $payload['code_verifier'] = $state['verifier'];
            $response = Http::timeout(15)->asForm()->post($endpoint, $payload);
            if (! $response->successful() || ! is_string($response->json('access_token'))) throw new \RuntimeException('Provider exchange failed');
            $access = $response->json('access_token');
            $identityResponse = Http::timeout(15)->withToken($access)->get($provider === 'google' ? 'https://openidconnect.googleapis.com/v1/userinfo' : $base.'/me', $provider === 'google' ? [] : ['fields' => 'id,name,email', 'appsecret_proof' => hash_hmac('sha256', $access, $c['client_secret'])]);
            if (! $identityResponse->successful()) throw new \RuntimeException('Identity lookup failed');
            $identity = $identityResponse->json();
            $subject = $identity[$provider === 'google' ? 'sub' : 'id'] ?? null;
            if (! is_string($subject) || $subject === '') throw new \RuntimeException('Missing subject');
            $user = DB::transaction(function () use ($provider, $subject, $identity) {
                $linked = DB::table('oauth_identities')->where('provider', $provider)->where('subject', $subject)->first();
                if ($linked) return User::find($linked->user_id);
                $email = $identity['email'] ?? null;
                if (! is_string($email) || ! filter_var($email, FILTER_VALIDATE_EMAIL) || ($provider === 'google' && ($identity['email_verified'] ?? false) !== true)) throw new \RuntimeException('Verified email required');
                // Never silently link an existing password account by provider email.
                if (User::withTrashed()->where('email', $email)->exists()) throw new \RuntimeException('Existing account requires explicit linking');
                $user = User::create(['email' => $email, 'username' => 'user_'.strtolower((string) Str::ulid()), 'display_name' => Str::limit($identity['name'] ?? 'Lume user', 80, ''), 'password' => Str::random(96), 'email_verified_at' => $provider === 'google' ? now() : null]);
                DB::table('oauth_identities')->insert(['user_id' => $user->id, 'provider' => $provider, 'subject' => $subject]);
                return $user;
            });
            if (! $user || $user->isSuspended() || $user->account_status !== 'active') throw new \RuntimeException('Account unavailable');
            Cache::put($resultKey, ['user_id' => $user->id], now()->addMinutes(5));
            return response('Login approved. Return to Lume to finish.')->header('Cache-Control', 'no-store')->header('Referrer-Policy', 'no-referrer');
        } catch (\Throwable) {
            // Provider exceptions may contain secrets. Do not log their bodies or URLs.
            Cache::put($resultKey, ['error' => 'OAUTH_FAILED'], now()->addMinutes(5));
            return response('Login failed. Return to Lume and try again.', 400)->header('Cache-Control', 'no-store');
        }
    }

    public function complete(Request $request, TokenService $tokens)
    {
        $request->validate(['ticket' => 'required|string|size:64']);
        $key = 'oauth:result:'.hash('sha256', $request->string('ticket')->toString());
        $result = Cache::lock($key.':lock', 15)->block(3, fn () => Cache::pull($key));
        if (! $result) return ApiResponse::success(['pending' => true]);
        if (isset($result['error'])) return ApiResponse::error('OAuth failed or cancelled', $result['error'], 422);
        $user = User::find($result['user_id']);
        if (! $user || $user->isSuspended() || $user->account_status !== 'active') return ApiResponse::error('Account unavailable', 'UNAUTHENTICATED', 401);
        return ApiResponse::success(['user' => (new AuthUserResource($user))->resolve($request), ...$tokens->issue($user, $request)]);
    }
}
