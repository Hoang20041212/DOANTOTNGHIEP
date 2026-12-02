<!doctype html>
<html lang="vi">
<head>
    <meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
    <title>{{ $title ?? 'Lume Admin' }}</title>
    <style>
        :root{--ink:#18212f;--muted:#667085;--line:#e4e7ec;--brand:#6d4aff;--bg:#f6f7fb;--danger:#b42318}*{box-sizing:border-box}body{margin:0;font:14px/1.45 system-ui;background:var(--bg);color:var(--ink)}a{color:inherit;text-decoration:none}.shell{display:grid;grid-template-columns:230px 1fr;min-height:100vh}.side{background:#111827;color:#fff;padding:22px 14px}.brand{font-size:22px;font-weight:800;padding:0 10px 18px}.side a{display:block;padding:9px 11px;border-radius:8px;color:#d1d5db}.side a:hover{background:#263244;color:#fff}.main{padding:24px;min-width:0}.top{display:flex;justify-content:space-between;align-items:center;margin-bottom:20px}.card{background:#fff;border:1px solid var(--line);border-radius:12px;padding:16px;margin-bottom:16px}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(175px,1fr));gap:12px}.metric strong{display:block;font-size:23px;margin-top:6px}.muted{color:var(--muted)}table{width:100%;border-collapse:collapse;background:#fff}th,td{text-align:left;padding:10px;border-bottom:1px solid var(--line);vertical-align:top}th{font-size:12px;text-transform:uppercase;color:var(--muted)}input,select,textarea,button{font:inherit;padding:8px 10px;border:1px solid #cfd4dc;border-radius:7px}textarea{width:100%;min-height:70px}button,.btn{cursor:pointer;background:var(--brand);color:#fff;border:0;display:inline-block;padding:8px 11px;border-radius:7px}.danger{background:var(--danger)}.filters,form.inline{display:flex;gap:8px;flex-wrap:wrap;align-items:center}.notice{padding:11px;border-radius:8px;margin-bottom:14px;background:#ecfdf3}.error{background:#fff1f0;color:#912018}.badge{display:inline-block;padding:3px 7px;border-radius:999px;background:#eef2ff;font-size:12px}.pagination{display:flex;gap:6px;margin-top:14px}.pagination a,.pagination span{padding:6px 9px;background:#fff;border:1px solid var(--line);border-radius:6px}.bar{height:9px;background:var(--brand);border-radius:5px;min-width:2px}.actions form{margin:6px 0}.scroll{overflow:auto}.preview{max-width:420px;white-space:pre-wrap;word-break:break-word}.avatar{width:36px;height:36px;border-radius:50%;object-fit:cover;background:#eee}
        @media(max-width:820px){.shell{display:block}.side{position:static}.side nav{display:flex;overflow:auto}.side a{white-space:nowrap}.main{padding:14px}.top{align-items:flex-start;gap:10px}.scroll{max-width:100vw}}
    </style>
</head>
<body><div class="shell"><aside class="side"><div class="brand">Lume Admin</div><nav>
    <a href="{{ route('admin.dashboard') }}">Dashboard</a>
    @if(auth()->user()->role === 'admin')<a href="{{ route('admin.users') }}">Users</a>@endif
    <a href="{{ route('admin.moderation') }}">Moderation</a><a href="{{ route('admin.reports') }}">Reports</a>
    @foreach(['posts'=>'Posts','comments'=>'Comments','moments'=>'Moments','products'=>'Products'] as $key=>$label)<a href="{{ route('admin.content',['type'=>$key]) }}">{{ $label }}</a>@endforeach
    @if(auth()->user()->role === 'admin')<a href="{{ route('admin.shops') }}">Shops</a><a href="{{ route('admin.orders') }}">Orders</a><a href="{{ route('admin.payments') }}">Payments</a><a href="{{ route('admin.audit') }}">Audit Logs</a>@endif
</nav></aside><main class="main"><div class="top"><div><h1 style="margin:0">{{ $title ?? 'Admin' }}</h1><div class="muted">{{ auth()->user()->display_name }} · {{ auth()->user()->role }}</div></div><form method="post" action="{{ route('admin.logout') }}">@csrf<button class="danger">Đăng xuất</button></form></div>
@if(session('status'))<div class="notice">{{ session('status') }}</div>@endif
@if($errors->any())<div class="notice error"><strong>Không thể thực hiện:</strong><ul>@foreach($errors->all() as $error)<li>{{ $error }}</li>@endforeach</ul></div>@endif
@yield('content')</main></div></body></html>
