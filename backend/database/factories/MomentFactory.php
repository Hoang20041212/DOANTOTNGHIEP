<?php

namespace Database\Factories;

use App\Models\Moment;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<Moment> */
class MomentFactory extends Factory
{
    public function definition(): array
    {
        return ['user_id' => User::factory(), 'media_url' => 'https://picsum.photos/seed/'.fake()->uuid().'/1080/1920', 'media_type' => 'image', 'caption' => fake()->sentence(6), 'expires_at' => now()->addDay(), 'view_count' => fake()->numberBetween(0, 250)];
    }
}
