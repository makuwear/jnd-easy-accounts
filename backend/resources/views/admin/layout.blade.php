<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>JND Eazy Accounts — Super Admin</title>
  <style>
    body { margin: 0; font-family: monospace, sans-serif; background: #ebf4fa; color: #111; }
    .topbar { background: #0987a6; color: #fff; padding: 12px 20px; display: flex; align-items: center; justify-content: space-between; }
    .nav { background: #01827b; display: flex; gap: 16px; padding: 10px 20px; flex-wrap: wrap; }
    .nav a { color: #fff; text-decoration: none; font-weight: bold; }
    .container { padding: 20px; max-width: 1280px; margin: 0 auto; }
    .grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(210px, 1fr)); gap: 12px; margin-bottom: 20px; }
    .card { background: #fff; border: 1px solid #b8ddd8; border-radius: 6px; padding: 14px; }
    .tile { background: #0987a6; color: #fff; border-radius: 6px; padding: 16px; }
    .tile .num { font-size: 32px; font-weight: bold; }
    table { width: 100%; border-collapse: collapse; background: #fff; }
    th { background: #01827b; color: #fff; padding: 8px; border: 1px solid #1B3280; text-align: left; font-size: 12px; }
    td { padding: 8px; border: 1px solid #b8ddd8; font-size: 12px; }
    .btn { background: #0987a6; color: #fff; border: none; padding: 6px 12px; border-radius: 4px; cursor: pointer; text-decoration: none; font-family: inherit; }
    .btn-danger { background: #c62828; }
    .status-ok { color: #008000; font-weight: bold; }
    .status-err { color: #ff0000; font-weight: bold; }
  </style>
</head>
<body>
  <div class="topbar">
    <div><strong>JND EAZY ACCOUNTS</strong> — SUPER ADMIN PANEL</div>
    @auth
    <form method="POST" action="{{ route('admin.logout') }}">@csrf<button class="btn" type="submit">Logout</button></form>
    @endauth
  </div>
  @auth
  <div class="nav">
    <a href="{{ route('admin.dashboard') }}">Dashboard</a>
    <a href="{{ route('admin.users') }}">Tenants / Users</a>
    <a href="{{ route('admin.companies') }}">Companies & Data</a>
    <a href="{{ route('admin.api_logs') }}">API Call Logs</a>
    <a href="{{ route('admin.payments') }}">Payment Gateway</a>
    <a href="{{ route('admin.currencies') }}">Currencies (ISO 4217)</a>
  </div>
  @endauth
  <div class="container">
    @if(session('status'))<div class="card" style="border-color:#008000;margin-bottom:12px;">{{ session('status') }}</div>@endif
    @yield('content')
  </div>
</body>
</html>
