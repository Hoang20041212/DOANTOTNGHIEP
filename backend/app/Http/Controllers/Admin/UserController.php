<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Report;
use App\Models\User;
use App\Services\AdminModerationService;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use Illuminate\View\View;

class UserController extends Controller
{
    public function index(Request $request): View
    {
        $query = User::query()->withCount(['followers', 'following', 'posts']);
        if ($q = trim((string) $request->query('q'))) {
            $query->where(fn (Builder $b) => $b->where('id', $q)->orWhere('display_name', 'like', "%{$q}%")->orWhere('username', 'like', "%{$q}%")->orWhere('email', 'like', "%{$q}%"));
        }
        if ($status = $request->query('status')) {
            $query->where('account_status', $status);
        }
        if ($role = $request->query('role')) {
            $query->where('role', $role);
        }
        if ($request->filled('verified')) {
            $query->where('is_verified', $request->boolean('verified'));
        }
        $users = $query->latest()->paginate(25)->withQueryString();

        return view('admin.users.index', compact('users'));
    }

    public function show(User $user): View
    {
        $user->loadCount(['followers', 'following', 'posts', 'comments', 'moments', 'orders'])->load(['shop', 'warnings.issuer', 'restrictions.issuer']);
        $reportCount = Report::where(fn (Builder $q) => $q->where(fn ($x) => $x->where('target_type', 'user')->where('target_id', $user->id))->orWhere(fn ($x) => $x->where('target_type', 'post')->whereIn('target_id', $user->posts()->select('id'))))->count();

        return view('admin.users.show', compact('user', 'reportCount'));
    }

    public function role(Request $request, User $user, AdminModerationService $service): RedirectResponse
    {
        $data = $request->validate(['role' => ['required', Rule::in(['user', 'moderator', 'admin'])], 'reason' => ['required', 'string', 'max:1000']]);
        abort_if($request->user()->is($user) && $data['role'] !== 'admin', 422, 'Không thể tự hạ quyền tài khoản đang đăng nhập.');
        $old = $user->role;
        $user->update(['role' => $data['role']]);
        $service->audit($request, 'USER_ROLE_CHANGED', $user, ['from' => $old, 'to' => $data['role'], 'reason' => $data['reason']]);

        return back()->with('status', 'Đã cập nhật vai trò.');
    }

    public function verification(Request $request, User $user, AdminModerationService $service): RedirectResponse
    {
        $data = $request->validate(['verified' => ['required', 'boolean'], 'reason' => ['required_if:verified,false', 'nullable', 'string', 'max:1000']]);
        $user->update(['is_verified' => $data['verified']]);
        $service->audit($request, $data['verified'] ? 'USER_VERIFIED' : 'USER_VERIFICATION_REMOVED', $user, ['reason' => $data['reason'] ?? null]);

        return back()->with('status', 'Đã cập nhật xác minh.');
    }

    public function warn(Request $request, User $user, AdminModerationService $service): RedirectResponse
    {
        $data = $request->validate(['reason' => ['required', 'string', 'max:2000'], 'is_private' => ['nullable', 'boolean']]);
        $service->warn($request, $user, $data['reason'], private: $request->boolean('is_private'));

        return back()->with('status', 'Đã gửi cảnh báo.');
    }

    public function suspend(Request $request, User $user, AdminModerationService $service): RedirectResponse
    {
        $data = $request->validate(['reason' => ['required', 'string', 'max:2000'], 'expires_at' => ['nullable', 'date', 'after:now']]);
        abort_if($request->user()->is($user), 422, 'Không thể tự khóa tài khoản đang đăng nhập.');
        $service->suspend($request, $user, $data['reason'], $data['expires_at'] ?? null);

        return back()->with('status', 'Đã khóa tài khoản.');
    }

    public function unsuspend(Request $request, User $user, AdminModerationService $service): RedirectResponse
    {
        $data = $request->validate(['reason' => ['required', 'string', 'max:2000']]);
        $service->unsuspend($request, $user, $data['reason']);

        return back()->with('status', 'Đã mở khóa tài khoản.');
    }

    public function restrict(Request $request, User $user, AdminModerationService $service): RedirectResponse
    {
        $data = $request->validate(['type' => ['required', Rule::in(['posting', 'commenting', 'selling'])], 'reason' => ['required', 'string', 'max:2000'], 'expires_at' => ['nullable', 'date', 'after:now']]);
        $service->restrict($request, $user, $data['type'], $data['reason'], $data['expires_at'] ?? null);

        return back()->with('status', 'Đã áp dụng hạn chế.');
    }
}
