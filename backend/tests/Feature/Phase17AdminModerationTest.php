<?php

namespace Tests\Feature;

use App\Models\AuditLog;
use App\Models\Post;
use App\Models\Product;
use App\Models\ProductCategory;
use App\Models\Report;
use App\Models\Shop;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class Phase17AdminModerationTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_routes_enforce_roles_on_backend(): void
    {
        $user = User::factory()->create(['role' => 'user']);
        $moderator = User::factory()->create(['role' => 'moderator']);
        $admin = User::factory()->create(['role' => 'admin']);

        $this->actingAs($user)->get('/admin')->assertForbidden();
        $this->actingAs($moderator)->get('/admin')->assertOk();
        $this->actingAs($moderator)->get('/admin/users')->assertForbidden();
        $this->actingAs($admin)->get('/admin/users')->assertOk();
        $this->actingAs($moderator)->post("/admin/users/{$user->id}/role", ['role' => 'admin', 'reason' => 'attempt'])->assertForbidden();
        $this->assertSame('user', $user->fresh()->role);
    }

    public function test_required_admin_web_pages_render_without_server_errors(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $this->get('/admin/login')->assertOk();
        foreach (['/admin', '/admin/users', '/admin/moderation', '/admin/reports', '/admin/posts', '/admin/comments', '/admin/moments', '/admin/products', '/admin/shops', '/admin/orders', '/admin/payments', '/admin/audit-logs'] as $path) {
            $this->actingAs($admin)->get($path)->assertOk();
        }
    }

    public function test_suspended_user_cannot_bypass_ui_with_direct_api_writes(): void
    {
        $user = User::factory()->create(['account_status' => 'suspended', 'suspension_reason' => 'Manual review']);
        $post = Post::factory()->create();
        $token = $this->tokenFor($user);

        $this->withToken($token)->postJson('/api/v1/posts', ['content' => 'blocked', 'visibility' => 'public'])->assertForbidden()->assertJsonPath('code', 'ACCOUNT_SUSPENDED');
        $this->withToken($token)->postJson("/api/v1/posts/{$post->id}/comments", ['content' => 'blocked'])->assertForbidden();
        $this->withToken($token)->postJson('/api/v1/moments', ['media_id' => '01ARZ3NDEKTSV4RRFFQ69G5FAV'])->assertForbidden();
        $this->withToken($token)->postJson('/api/v1/products', [])->assertForbidden();
    }

    public function test_expired_temporary_suspension_is_evaluated_automatically(): void
    {
        $user = User::factory()->create(['account_status' => 'suspended', 'suspended_until' => now()->subMinute()]);
        $this->withToken($this->tokenFor($user))->postJson('/api/v1/posts', ['content' => 'Allowed again', 'visibility' => 'public'])->assertCreated();
        $this->assertSame('active', $user->fresh()->account_status);
    }

    public function test_suspended_login_returns_safe_status_and_expired_login_recovers(): void
    {
        $blocked = User::factory()->create(['password' => 'password', 'account_status' => 'suspended', 'suspension_reason' => 'Policy', 'suspended_until' => now()->addHour()]);
        $this->postJson('/api/v1/auth/login', ['login' => $blocked->email, 'password' => 'password'])->assertForbidden()->assertJsonPath('code', 'ACCOUNT_SUSPENDED')->assertJsonPath('errors.reason', 'Policy');

        $expired = User::factory()->create(['password' => 'password', 'account_status' => 'suspended', 'suspended_until' => now()->subMinute()]);
        $this->postJson('/api/v1/auth/login', ['login' => $expired->email, 'password' => 'password'])->assertOk()->assertJsonPath('data.user.account_status', 'active');
    }

    public function test_manual_report_removal_notifies_owner_and_writes_audit_log(): void
    {
        $owner = User::factory()->create();
        $reporter = User::factory()->create();
        $moderator = User::factory()->create(['role' => 'moderator']);
        $post = Post::factory()->for($owner, 'author')->create();
        $report = Report::create(['reporter_id' => $reporter->id, 'target_type' => 'post', 'target_id' => $post->id, 'reason' => 'spam', 'status' => 'pending']);

        $this->actingAs($moderator)->post("/admin/reports/{$report->id}/start")->assertRedirect();
        $this->actingAs($moderator)->post("/admin/content/post/{$post->id}/remove", ['reason' => 'Vi phạm', 'report_id' => $report->id])->assertRedirect();

        $this->assertSoftDeleted('posts', ['id' => $post->id]);
        $this->assertDatabaseHas('reports', ['id' => $report->id, 'status' => 'resolved', 'resolution' => 'content_removed']);
        $this->assertDatabaseHas('audit_logs', ['actor_user_id' => $moderator->id, 'action' => 'CONTENT_REMOVED', 'target_id' => $post->id]);
        $this->assertDatabaseHas('notifications', ['user_id' => $owner->id, 'reference_type' => 'moderation_status']);
    }

    public function test_audit_logs_have_no_delete_route_and_payments_are_read_only(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        AuditLog::create(['actor_user_id' => $admin->id, 'actor_role' => 'admin', 'action' => 'TEST', 'created_at' => now()]);
        $this->actingAs($admin)->delete('/admin/audit-logs/'.AuditLog::first()->id)->assertNotFound();
        $this->actingAs($admin)->post('/admin/payments/fake/mark-paid')->assertNotFound();
    }

    public function test_shop_suspension_hides_products_but_reactivation_restores_catalog(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $seller = User::factory()->create(['is_verified' => true]);
        $buyer = User::factory()->create();
        $shop = Shop::create(['owner_user_id' => $seller->id, 'name' => 'Moderated Shop', 'slug' => 'moderated-shop', 'status' => 'active']);
        $category = ProductCategory::create(['name' => 'Phase 17', 'slug' => 'phase-17', 'is_active' => true]);
        $product = Product::create(['shop_id' => $shop->id, 'category_id' => $category->id, 'name' => 'Visible Product', 'slug' => 'visible-product', 'price' => 1000, 'stock' => 2, 'status' => 'active']);
        $token = $this->tokenFor($buyer);

        $this->withToken($token)->getJson('/api/v1/products')->assertOk()->assertJsonPath('data.0.id', $product->id);
        $this->actingAs($admin)->post("/admin/shops/{$shop->id}/status", ['status' => 'suspended', 'reason' => 'Policy review'])->assertRedirect();
        $this->withToken($token)->getJson('/api/v1/products')->assertOk()->assertJsonCount(0, 'data');
        $this->withToken($this->tokenFor($seller))->postJson('/api/v1/products', [])->assertForbidden();
        $this->actingAs($admin)->post("/admin/shops/{$shop->id}/status", ['status' => 'active', 'reason' => 'Review complete'])->assertRedirect();
        $this->withToken($token)->getJson('/api/v1/products')->assertOk()->assertJsonPath('data.0.id', $product->id);
    }
}
