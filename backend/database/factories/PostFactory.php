<?php

namespace Database\Factories;

use App\Models\Post;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<Post> */
class PostFactory extends Factory
{
    public function definition(): array
    {
        return ['author_id' => User::factory(), 'content' => fake()->paragraph(), 'visibility' => fake()->randomElement(['public', 'public', 'followers']), 'shared_post_id' => null];
    }
}
