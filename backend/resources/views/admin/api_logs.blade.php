@extends('admin.layout')
@section('content')
<div class="card">
  <div style="display:flex;justify-content:space-between;align-items:center;">
    <h2 style="margin-top:0;">API Call Logs</h2>
    <a class="btn" href="{{ route('admin.api_logs.export') }}">Export CSV</a>
  </div>
  <form method="GET" style="margin-bottom:12px;display:flex;gap:8px;flex-wrap:wrap;">
    <input type="text" name="endpoint" value="{{ request('endpoint') }}" placeholder="Endpoint..." style="padding:6px;">
    <select name="method" style="padding:6px;"><option value="">All Methods</option><option>GET</option><option>POST</option><option>PUT</option><option>DELETE</option></select>
    <input type="text" name="status" value="{{ request('status') }}" placeholder="Status code" style="padding:6px;width:100px;">
    <button class="btn" type="submit">Filter</button>
  </form>
  <table>
    <thead><tr><th>Time</th><th>Method</th><th>Endpoint</th><th>User</th><th>Company</th><th>Status</th><th>Latency</th><th>Payload / Error</th></tr></thead>
    <tbody>
      @foreach($logs as $l)
      <tr>
        <td>{{ $l->created_at }}</td>
        <td>{{ $l->method }}</td>
        <td>{{ $l->endpoint }}</td>
        <td>{{ $l->user_id ?? '-' }}</td>
        <td>{{ $l->company_id ?? '-' }}</td>
        <td class="{{ $l->status_code >= 400 ? 'status-err' : 'status-ok' }}">{{ $l->status_code }}</td>
        <td>{{ $l->latency_ms }} ms</td>
        <td>
          <code>{{ json_encode($l->request_payload) }}</code>
          @if($l->status_code >= 400 && $l->error_message)
            <div style="color:#c62828;font-size:11px;margin-top:4px;">{{ $l->error_message }}</div>
          @endif
        </td>
      </tr>
      @endforeach
    </tbody>
  </table>
  <div style="margin-top:12px;">{{ $logs->links() }}</div>
</div>
@endsection
