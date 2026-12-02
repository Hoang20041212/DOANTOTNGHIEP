<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\AuditLog;
use Illuminate\Http\Request;
use Illuminate\View\View;

class AuditLogController extends Controller
{
    public function __invoke(Request $request): View
    {
        $query = AuditLog::with('actor');
        if ($actor = $request->query('actor')) {
            $query->where('actor_user_id', $actor);
        }
        if ($action = $request->query('action')) {
            $query->where('action', $action);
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
        $logs = $query->latest('created_at')->paginate(50)->withQueryString();

        return view('admin.audit', compact('logs'));
    }
}
