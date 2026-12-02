<?php

namespace Database\Seeders;

use App\Models\Comment;
use App\Models\Conversation;
use App\Models\Message;
use App\Models\Moment;
use App\Models\Post;
use App\Models\PostMedia;
use App\Models\Product;
use App\Models\ProductCategory;
use App\Models\Shop;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        $demo = User::factory()->create(['username' => 'demo', 'email' => 'demo@lume.vn', 'password' => 'Lume123!', 'display_name' => 'Lume Demo', 'is_verified' => true]);
        $users = User::factory(9)->create()->prepend($demo)->values();
        $posts = Post::factory(30)->recycle($users)->create();

        foreach ($posts->take(10) as $index => $post) {
            PostMedia::create(['post_id' => $post->id, 'type' => 'image', 'url' => "https://picsum.photos/seed/lume-{$index}/1200/900", 'width' => 1200, 'height' => 900, 'sort_order' => 0]);
        }

        $this->seedPairs('follows', 20, fn () => ['follower_id' => $users->random()->id, 'following_id' => $users->random()->id, 'created_at' => now()], fn (array $row) => $row['follower_id'] !== $row['following_id']);
        Comment::factory(40)->recycle($users)->recycle($posts)->create();
        $this->seedPairs('post_likes', 60, fn () => ['post_id' => $posts->random()->id, 'user_id' => $users->random()->id, 'created_at' => now()]);
        $this->seedPairs('saved_posts', 20, fn () => ['post_id' => $posts->random()->id, 'user_id' => $users->random()->id, 'created_at' => now()]);
        Moment::factory(10)->recycle($users)->create();
        $this->seedChat($demo, $users->skip(1)->take(8)->values());
        $this->call(CommerceSeeder::class);
    }

    private function seedCommerce($users): void
    {
        $categories = collect([
            ['Công nghệ', 'cong-nghe', 'devices'], ['Thời trang', 'thoi-trang', 'checkroom'],
            ['Nhà cửa', 'nha-cua', 'home'], ['Làm đẹp', 'lam-dep', 'spa'],
            ['Thể thao', 'the-thao', 'fitness_center'], ['Sách', 'sach', 'menu_book'],
            ['Phụ kiện', 'phu-kien', 'watch'], ['Đời sống', 'doi-song', 'eco'],
        ])->map(fn ($row, $index) => ProductCategory::create(['name' => $row[0], 'slug' => $row[1], 'icon' => $row[2], 'sort_order' => $index, 'is_active' => true]));

        $shops = $users->take(7)->values()->map(fn (User $owner, int $index) => Shop::create([
            'owner_user_id' => $owner->id,
            'name' => ['Lume Tech', 'Mây Studio', 'Nhà Mộc', 'An Beauty', 'Motion Lab', 'Trang Sách', 'Mộc Accessories'][$index],
            'slug' => ['lume-tech', 'may-studio', 'nha-moc', 'an-beauty', 'motion-lab', 'trang-sach', 'moc-accessories'][$index],
            'logo_url' => 'https://res.cloudinary.com/demo/image/upload/w_200,h_200,c_fill/sample.jpg',
            'description' => 'Gian hàng chính hãng trên Lume.',
            'rating' => 4.5 + ($index % 5) / 10,
            'status' => 'active',
        ]));

        $images = ['sample', 'woman', 'dog', 'bike', 'shoes', 'coffee', 'balloons', 'brown_sheep'];
        for ($index = 0; $index < 30; $index++) {
            $category = $categories[$index % $categories->count()];
            $shop = $shops[$index % $shops->count()];
            $price = 89000 + $index * 17000;
            $product = Product::create([
                'shop_id' => $shop->id,
                'category_id' => $category->id,
                'name' => $category->name.' Lume '.str_pad((string) ($index + 1), 2, '0', STR_PAD_LEFT),
                'slug' => $category->slug.'-lume-'.($index + 1),
                'description' => 'Sản phẩm tuyển chọn, thông tin và tồn kho được đồng bộ trực tiếp từ Lume.',
                'price' => $price,
                'original_price' => $index % 3 === 0 ? $price + 60000 : null,
                'stock' => 8 + ($index % 25),
                'sold_count' => $index * 13,
                'rating' => 4.1 + ($index % 9) / 10,
                'status' => 'active',
            ]);
            foreach ([0, 1] as $sort) {
                $key = $images[($index + $sort) % count($images)];
                $media = PostMedia::create([
                    'user_id' => $shop->owner_user_id,
                    'type' => 'image',
                    'provider' => 'cloudinary',
                    'public_id' => 'seed/commerce/'.$product->id.'/'.$sort,
                    'url' => "https://res.cloudinary.com/demo/image/upload/w_1200,h_1200,c_fill/{$key}.jpg",
                    'thumbnail_url' => "https://res.cloudinary.com/demo/image/upload/w_500,h_500,c_fill/{$key}.jpg",
                    'width' => 1200,
                    'height' => 1200,
                    'status' => 'attached_product',
                    'sort_order' => 0,
                ]);
                DB::table('product_media')->insert(['id' => (string) Str::ulid(), 'product_id' => $product->id, 'media_id' => $media->id, 'sort_order' => $sort, 'created_at' => now(), 'updated_at' => now()]);
            }
        }
    }

    private function seedChat(User $demo, $partners): void
    {
        foreach ($partners as $conversationIndex => $partner) {
            $conversation = Conversation::create(['type' => 'direct', 'direct_key' => Conversation::directKey($demo->id, $partner->id)]);
            $conversation->members()->attach([
                $demo->id => ['joined_at' => now()->subDays(10)],
                $partner->id => ['joined_at' => now()->subDays(10)],
            ]);
            $messages = collect();
            for ($index = 0; $index < 10; $index++) {
                $messages->push(Message::create([
                    'conversation_id' => $conversation->id,
                    'sender_id' => $index % 2 === 0 ? $demo->id : $partner->id,
                    'type' => 'text',
                    'content' => 'Tin nhắn mẫu '.($index + 1).' trong cuộc trò chuyện '.($conversationIndex + 1),
                    'created_at' => now()->subMinutes((8 - $conversationIndex) * 100 + (10 - $index)),
                    'updated_at' => now()->subMinutes((8 - $conversationIndex) * 100 + (10 - $index)),
                ]));
            }
            $last = $messages->last();
            $conversation->update(['last_message_id' => $last->id, 'updated_at' => $last->created_at]);
            DB::table('conversation_members')->where(['conversation_id' => $conversation->id, 'user_id' => $demo->id])->update(['last_read_message_id' => $messages[7]->id]);
            DB::table('conversation_members')->where(['conversation_id' => $conversation->id, 'user_id' => $partner->id])->update(['last_read_message_id' => $last->id]);
            DB::table('message_reactions')->insert(['message_id' => $messages[4]->id, 'user_id' => $partner->id, 'reaction' => ['heart', 'like', 'laugh', 'wow'][$conversationIndex % 4], 'created_at' => now()]);
        }
    }

    private function seedPairs(string $table, int $target, callable $factory, ?callable $accept = null): void
    {
        while (DB::table($table)->count() < $target) {
            $row = $factory();
            if (! $accept || $accept($row)) {
                DB::table($table)->insertOrIgnore($row);
            }
        }
    }
}
