<?php

namespace App\Console\Commands;

use App\Models\AuditLog;
use App\Models\User;
use Illuminate\Console\Command;

class GrantAdminRole extends Command
{
    protected $signature = 'admin:grant {identifier : Existing user email or username} {--role=admin : admin or moderator}';

    protected $description = 'Grant an existing user an administrative role without creating a separate admin account';

    public function handle(): int
    {
        $role = (string) $this->option('role');
        if (! in_array($role, ['admin', 'moderator'], true)) {
            $this->error('Role must be admin or moderator.');

            return self::INVALID;
        }
        $identifier = (string) $this->argument('identifier');
        $user = User::where('email', $identifier)->orWhere('username', $identifier)->first();
        if (! $user) {
            $this->error('Existing user not found.');

            return self::FAILURE;
        }
        $previous = $user->role;
        $user->update(['role' => $role]);
        AuditLog::create(['actor_user_id' => null, 'actor_role' => 'system', 'action' => 'USER_ROLE_CHANGED_CLI', 'target_type' => 'User', 'target_id' => $user->id, 'metadata' => ['from' => $previous, 'to' => $role], 'created_at' => now()]);
        $this->info("{$user->username} now has the {$role} role.");

        return self::SUCCESS;
    }
}
