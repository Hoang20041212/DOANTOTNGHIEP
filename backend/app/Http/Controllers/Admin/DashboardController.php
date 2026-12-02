<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Comment;
use App\Models\Moment;
use App\Models\Order;
use App\Models\Payment;
use App\Models\Post;
use App\Models\Product;
use App\Models\Report;
use App\Models\Shop;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\View\View;

class DashboardController extends Controller
{
    public function __invoke(Request $request): View
    {
        $days = in_array((int) $request->query('days', 7), [1, 7, 30], true) ? (int) $request->query('days', 7) : 7;
        $from = now()->subDays($days - 1)->startOfDay();
        $metrics = [
            'Tổng Users' => User::count(), 'Users active' => User::where('account_status', 'active')->count(),
            'Users suspended' => User::where('account_status', 'suspended')->count(), 'Verified Users' => User::where('is_verified', true)->count(),
            'Tổng Posts' => Post::withTrashed()->count(), 'Tổng Moments' => Moment::withTrashed()->count(),
            'Tổng Products' => Product::withTrashed()->count(), 'Active Shops' => Shop::where('status', 'active')->count(),
            'Pending Reports' => Report::whereIn('status', ['pending', 'reviewing'])->count(), 'Orders hôm nay' => Order::whereDate('created_at', today())->count(),
            'GMV đã thanh toán' => Payment::where('status', 'paid')->whereNotNull('paid_at')->sum('amount'),
        ];
        $content = [
            'posts' => Post::where('created_at', '>=', $from)->count(),
            'comments' => Comment::where('created_at', '>=', $from)->count(),
            'moments' => Moment::where('created_at', '>=', $from)->count(),
            'reports' => Report::where('created_at', '>=', $from)->count(),
            'removed' => Post::withTrashed()->where('removed_at', '>=', $from)->count()
                + Comment::withTrashed()->where('removed_at', '>=', $from)->count()
                + Moment::withTrashed()->where('removed_at', '>=', $from)->count()
                + Product::withTrashed()->where('removed_at', '>=', $from)->count(),
        ];
        $growth = User::query()->where('created_at', '>=', $from)->selectRaw('DATE(created_at) day, COUNT(*) total')->groupBy('day')->orderBy('day')->get();
        $commerce = ['orders' => Order::where('created_at', '>=', $from)->count(), 'delivered' => Order::where('status', 'delivered')->where('created_at', '>=', $from)->count(), 'cancelled' => Order::where('status', 'cancelled')->where('created_at', '>=', $from)->count()];

        return view('admin.dashboard', compact('days', 'metrics', 'content', 'growth', 'commerce'));
    }
}
