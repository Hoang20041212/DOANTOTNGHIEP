<?php

namespace Database\Seeders;

use App\Models\PostMedia;
use App\Models\Product;
use App\Models\ProductCategory;
use App\Models\Shop;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class CommerceSeeder extends Seeder
{
    public function run(): void
    {
        $users = User::query()->oldest()->take(7)->get();
        if ($users->count() < 7) {
            $this->command?->warn('CommerceSeeder cần ít nhất 7 users; bỏ qua.');

            return;
        }
        $categoryRows = [
            ['Công nghệ', 'cong-nghe', 'devices'], ['Thời trang', 'thoi-trang', 'checkroom'],
            ['Nhà cửa', 'nha-cua', 'home'], ['Làm đẹp', 'lam-dep', 'spa'],
            ['Thể thao', 'the-thao', 'fitness_center'], ['Sách', 'sach', 'menu_book'],
            ['Phụ kiện', 'phu-kien', 'watch'], ['Đời sống', 'doi-song', 'eco'],
        ];
        $categories = collect($categoryRows)->map(fn ($row, $index) => ProductCategory::query()->updateOrCreate(
            ['slug' => $row[1]],
            ['name' => $row[0], 'icon' => $row[2], 'sort_order' => $index, 'is_active' => true],
        ));
        $shopNames = ['Lume Tech', 'Mây Studio', 'Nhà Mộc', 'An Beauty', 'Motion Lab', 'Trang Sách', 'Mộc Accessories'];
        $shopSlugs = ['lume-tech', 'may-studio', 'nha-moc', 'an-beauty', 'motion-lab', 'trang-sach', 'moc-accessories'];
        $shops = $users->values()->map(fn (User $owner, int $index) => Shop::query()->updateOrCreate(
            ['owner_user_id' => $owner->id],
            ['name' => $shopNames[$index], 'slug' => $shopSlugs[$index], 'logo_url' => 'https://res.cloudinary.com/demo/image/upload/w_200,h_200,c_fill/sample.jpg', 'description' => 'Gian hàng chính hãng trên Lume.', 'rating' => 4.5 + ($index % 5) / 10, 'status' => 'active'],
        ));
        $images = ['sample', 'woman', 'dog', 'bike', 'shoes', 'coffee', 'balloons', 'brown_sheep'];
        for ($index = 0; $index < 30; $index++) {
            $category = $categories[$index % 8];
            $shop = $shops[$index % 7];
            $price = 89000 + $index * 17000;
            $product = Product::query()->updateOrCreate(['slug' => $category->slug.'-lume-'.($index + 1)], [
                'shop_id' => $shop->id, 'category_id' => $category->id,
                'name' => $category->name.' Lume '.str_pad((string) ($index + 1), 2, '0', STR_PAD_LEFT),
                'description' => 'Sản phẩm tuyển chọn, thông tin và tồn kho được đồng bộ trực tiếp từ Lume.',
                'price' => $price, 'original_price' => $index % 3 === 0 ? $price + 60000 : null,
                'stock' => 8 + ($index % 25), 'sold_count' => $index * 13,
                'rating' => 4.1 + ($index % 9) / 10, 'status' => 'active',
            ]);
            if ($product->media()->exists()) {
                continue;
            }
            foreach ([0, 1] as $sort) {
                $key = $images[($index + $sort) % count($images)];
                $media = PostMedia::create(['user_id' => $shop->owner_user_id, 'type' => 'image', 'provider' => 'cloudinary', 'public_id' => 'seed/commerce/'.$product->id.'/'.$sort, 'url' => "https://res.cloudinary.com/demo/image/upload/w_1200,h_1200,c_fill/{$key}.jpg", 'thumbnail_url' => "https://res.cloudinary.com/demo/image/upload/w_500,h_500,c_fill/{$key}.jpg", 'width' => 1200, 'height' => 1200, 'status' => 'attached_product', 'sort_order' => 0]);
                DB::table('product_media')->insert(['id' => (string) Str::ulid(), 'product_id' => $product->id, 'media_id' => $media->id, 'sort_order' => $sort, 'created_at' => now(), 'updated_at' => now()]);
            }
        }
    }
}
