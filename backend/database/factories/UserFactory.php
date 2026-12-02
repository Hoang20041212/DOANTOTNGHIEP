<?php

namespace Database\Factories;

use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Facades\Hash;

/** @extends Factory<User> */
class UserFactory extends Factory
{
    protected static ?string $password;

    public function definition(): array
    {
        return [
            'username' => fake()->unique()->userName(), 'email' => fake()->unique()->safeEmail(),
            'password' => static::$password ??= Hash::make('password'), 'display_name' => fake()->name(),
            'avatar_url' => 'https://i.pravatar.cc/300?u='.fake()->uuid(), 'cover_url' => 'https://picsum.photos/seed/'.fake()->uuid().'/1200/400',
            'bio' => fake()->sentence(), 'location' => fake()->city(), 'website' => fake()->url(),
            'is_verified' => fake()->boolean(20), 'account_status' => 'active', 'email_verified_at' => now(),
        ];
    }

    public function unverified(): static
    {
        return $this->state(fn () => ['email_verified_at' => null]);
    }
}
