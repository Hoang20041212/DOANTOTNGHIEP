<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Comment;
use App\Models\Moment;
use App\Models\Post;
use App\Models\Product;
use App\Models\Report;
use App\Models\User;
use App\Services\AdminModerationService;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use Illuminate\View\View;

class ModerationController extends Controller
{
    public function queue(Request $request): View
    {
        $reports = $this->reportQuery($request)->whereIn('status', ['pending', 'reviewing'])
            ->orderByRaw("CASE reason WHEN 'violence' THEN 0 WHEN 'sexual' THEN 1 WHEN 'hate' THEN 2 ELSE 3 END")
            ->oldest()->paginate(25)->withQueryString();

        return view('admin.reports.index', ['reports' => $reports, 'title' => 'Manual Moderation Queue']);
    }

    public function reports(Request $request): View
    {
        $reports = $this->reportQuery($request)->latest()->paginate(25)->withQueryString();

        return view('admin.reports.index', ['reports' => $reports, 'title' => 'Reports']);
    }

    public function show(Report $report): View
    {
        $report->load(['reporter', 'reviewer']);
        $target = $this->target($report);
        $history = Report::where('target_type', $report->target_type)->where('target_id', $report->target_id)->latest()->get();

        return view('admin.reports.show', compact('report', 'target', 'history'));
    }

    public function start(Request $request, Report $report, AdminModerationService $service): RedirectResponse
    {
        abort_unless(in_array($report->status, ['pending', 'reviewing'], true), 422);
        $service->reviewReport($request, $report);

        return back()->with('status', 'Đã bắt đầu xem xét.');
    }

    public function resolve(Request $request, Report $report, AdminModerationService $service): RedirectResponse
    {
        $data = $request->validate(['status' => ['required', Rule::in(['resolved', 'rejected'])], 'resolution' => ['required', 'string', 'max:80'], 'internal_note' => ['nullable', 'string', 'max:3000']]);
        $service->resolveReport($request, $report, $data['status'], $data['resolution'], $data['internal_note'] ?? null);

        return back()->with('status', 'Đã xử lý báo cáo.');
    }

    public function content(Request $request, string $type): View
    {
        $class = match ($type) {
            'posts' => Post::class, 'comments' => Comment::class, 'moments' => Moment::class, 'products' => Product::class, default => abort(404)
        };
        $query = $class::withTrashed();
        if ($type === 'posts') {
            $query->with('author')->withCount(['likedBy', 'comments']);
        }
        if ($type === 'comments') {
            $query->with(['user', 'post']);
        }
        if ($type === 'moments') {
            $query->with('user');
        }
        if ($type === 'products') {
            $query->with(['shop.owner', 'media']);
        }
        if ($q = trim((string) $request->query('q'))) {
            $searchColumn = match ($type) {
                'products' => 'name', 'moments' => 'caption', default => 'content'
            };
            $query->where(fn (Builder $b) => $b->where('id', $q)->orWhere($searchColumn, 'like', "%{$q}%"));
        }
        if ($request->query('status') === 'removed') {
            $query->onlyTrashed();
        }
        $items = $query->latest()->paginate(25)->withQueryString();

        return view('admin.content.index', compact('items', 'type'));
    }

    public function remove(Request $request, string $type, string $id, AdminModerationService $service): RedirectResponse
    {
        $data = $request->validate(['reason' => ['required', 'string', 'max:2000'], 'report_id' => ['nullable', 'ulid', 'exists:reports,id']]);
        $service->removeContent($request, $type, $id, $data['reason']);
        if (! empty($data['report_id'])) {
            $service->resolveReport($request, Report::findOrFail($data['report_id']), 'resolved', 'content_removed', null);
        }

        return back()->with('status', 'Đã gỡ nội dung và thông báo cho chủ sở hữu.');
    }

    public function restore(Request $request, string $type, string $id, AdminModerationService $service): RedirectResponse
    {
        $data = $request->validate(['reason' => ['required', 'string', 'max:2000']]);
        $service->restoreContent($request, $type, $id, $data['reason']);

        return back()->with('status', 'Đã khôi phục nội dung.');
    }

    private function reportQuery(Request $request): Builder
    {
        $query = Report::query()->with(['reporter', 'reviewer']);
        if ($status = $request->query('status')) {
            $query->where('status', $status);
        }
        if ($type = $request->query('target_type')) {
            $query->where('target_type', $type);
        }
        if ($from = $request->query('from')) {
            $query->whereDate('created_at', '>=', $from);
        }
        if ($to = $request->query('to')) {
            $query->whereDate('created_at', '<=', $to);
        }

        return $query;
    }

    private function target(Report $report): mixed
    {
        $class = match ($report->target_type) {
            'post' => Post::class, 'comment' => Comment::class, 'moment' => Moment::class, 'product' => Product::class, 'user' => User::class, default => null
        };

        return $class ? $class::withTrashed()->find($report->target_id) : null;
    }
}
