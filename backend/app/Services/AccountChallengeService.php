<?php
namespace App\Services;

use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Str;

class AccountChallengeService
{
    public function send(User $user, string $purpose): ?string
    {
        // Never send secrets through Laravel's log mailer or return them in production.
        if (! app()->runningUnitTests() && in_array(config('mail.default'), ['log', 'array'], true)) {
            abort(503, 'Email delivery is not configured');
        }
        $token = Str::random(64);
        DB::table('account_challenges')->updateOrInsert(
            ['user_id' => $user->id, 'purpose' => $purpose],
            ['id' => hash('sha256', $user->id.':'.$purpose), 'token_hash' => hash('sha256', $token), 'expires_at' => now()->addMinutes(15)]
        );
        Mail::raw("Your {$purpose} code (expires in 15 minutes): {$token}\nEnter this code in Security / Reset password. If you did not request this, ignore this email.", function ($message) use ($user, $purpose) {
            $message->to($user->email)->subject('Lume: '.$purpose);
        });
        return app()->runningUnitTests() ? $token : null;
    }

    // Caller must hold a database transaction; consume and account mutation commit together.
    public function consume(User $user, string $purpose, string $token): bool
    {
        $query = DB::table('account_challenges')->where('user_id', $user->id)->where('purpose', $purpose);
        $row = (clone $query)->lockForUpdate()->first();
        if (! $row || now()->greaterThanOrEqualTo($row->expires_at) || ! hash_equals($row->token_hash, hash('sha256', $token))) {
            return false;
        }
        $query->delete();
        return true;
    }
}
