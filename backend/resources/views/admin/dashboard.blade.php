@extends('admin.layout')
@section('content')
<div class="grid">
  <div class="tile"><div class="num">{{ $stats['users'] }}</div><div>TENANTS / USERS</div></div>
  <div class="tile"><div class="num">{{ $stats['companies'] }}</div><div>COMPANIES</div></div>
  <div class="tile"><div class="num">{{ $stats['vouchers'] }}</div><div>VOUCHERS</div></div>
  <div class="tile"><div class="num">{{ $stats['api_calls_24h'] }}</div><div>API CALLS (24H)</div></div>
  <div class="tile"><div class="num">{{ $stats['api_errors_24h'] }}</div><div>API ERRORS (24H)</div></div>
  <div class="tile"><div class="num">₹{{ number_format($stats['revenue'], 2) }}</div><div>GATEWAY REVENUE</div></div>
</div>
<div class="card" style="margin-bottom:16px;">
  <strong>Google Drive Cloud Storage:</strong>
  Folder ID <code>{{ $stats['drive_folder_id'] }}</code> —
  @if($stats['drive_connected'])<span class="status-ok">CONNECTED (5 TB Drive API)</span>@else<span class="status-err">CREDENTIALS NOT CONFIGURED (Using local fallback until env vars set)</span>@endif
</div>
<div class="card">
  <h3 style="margin-top:0;">Recent API Calls</h3>
  <table>
    <thead><tr><th>Time</th><th>Method</th><th>Endpoint</th><th>User</th><th>Company</th><th>Status</th><th>Latency</th><th>IP</th></tr></thead>
    <tbody>
      @foreach($recentLogs as $l)
      <tr>
        <td>{{ $l->created_at }}</td>
        <td>{{ $l->method }}</td>
        <td>{{ $l->endpoint }}</td>
        <td>{{ $l->user_id ?? '-' }}</td>
        <td>{{ $l->company_id ?? '-' }}</td>
        <td class="{{ $l->status_code >= 400 ? 'status-err' : 'status-ok' }}">{{ $l->status_code }}</td>
        <td>{{ $l->latency_ms }} ms</td>
        <td>{{ $l->ip_address }}</td>
      </tr>
      @endforeach
    </tbody>
  </table>
</div>
@endsection
