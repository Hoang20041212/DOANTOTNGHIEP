<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Models\Payment;
use App\Models\Shop;
use App\Services\AdminModerationService;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use Illuminate\View\View;

class CommerceController extends Controller
{
    public function shops(Request $request): View
    {
        $query = Shop::withTrashed()->with('owner')->withCount(['products'])->withCount(['orders as orders_count']);
        if ($q = trim((string) $request->query('q'))) {
            $query->where(fn (Builder $b) => $b->where('id', $q)->orWhere('name', 'like', "%{$q}%"));
        }
        if ($status = $request->query('status')) {
            $query->where('status', $status);
        }
        $items = $query->latest()->paginate(25)->withQueryString();
        $type = 'shops';

        return view('admin.commerce.index', compact('items', 'type'));
    }

    public function shopStatus(Request $request, Shop $shop, AdminModerationService $service): RedirectResponse
    {
        $data = $request->validate(['status' => ['required', Rule::in(['active', 'suspended'])], 'reason' => ['required', 'string', 'max:2000']]);
        $service->setShopStatus($request, $shop, $data['status'], $data['reason']);

        return back()->with('status', 'Đã cập nhật gian hàng.');
    }

    public function orders(Request $request): View
    {
        $query = Order::with(['user', 'shop.owner', 'payments', 'shipment', 'items']);
        if ($q = trim((string) $request->query('q'))) {
            $query->where(fn (Builder $b) => $b->where('id', $q)->orWhere('order_code', 'like', "%{$q}%"));
        }
        if ($status = $request->query('status')) {
            $query->where('status', $status);
        }
        $items = $query->latest()->paginate(25)->withQueryString();
        $type = 'orders';

        return view('admin.commerce.index', compact('items', 'type'));
    }

    public function order(Order $order): View
    {
        return view('admin.commerce.order', ['order' => $order->load(['user', 'shop.owner', 'items', 'payments', 'shipment'])]);
    }

    public function payments(Request $request): View
    {
        $query = Payment::with(['user', 'order.shop']);
        if ($status = $request->query('status')) {
            $query->where('status', $status);
        }
        if ($provider = $request->query('provider')) {
            $query->where('provider', $provider);
        }
        $items = $query->latest()->paginate(25)->withQueryString();
        $type = 'payments';

        return view('admin.commerce.index', compact('items', 'type'));
    }
}
