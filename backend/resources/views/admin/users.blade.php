@extends('admin.layout')
@section('content')
<div class="card">
  <h2 style="margin-top:0;">Tenants & Users</h2>
  <form method="GET" style="margin-bottom:12px;">
    <input type="text" name="q" value="{{ request('q') }}" placeholder="Search name or email..." style="padding:6px;width:260px;">
    <button class="btn" type="submit">Search</button>
  </form>
  <table>
    <thead><tr><th>ID</th><th>Name</th><th>Email</th><th>Companies</th><th>Status</th><th>Actions</th></tr></thead>
    <tbody>
      @foreach($users as $u)
      <tr>
        <td>{{ $u->id }}</td>
        <td>{{ $u->name }}</td>
        <td>{{ $u->email }}</td>
        <td>{{ $u->companies_count }}</td>
        <td class="{{ $u->is_active ? 'status-ok' : 'status-err' }}">{{ $u->is_active ? 'Active' : 'Disabled' }}</td>
        <td style="display:flex;gap:6px;flex-wrap:wrap;">
          <form method="POST" action="{{ route('admin.users.toggle', $u->id) }}">@csrf<button class="btn" type="submit">{{ $u->is_active ? 'Disable' : 'Enable' }}</button></form>
          <form method="POST" action="{{ route('admin.users.force_logout', $u->id) }}">@csrf<button class="btn btn-danger" type="submit">Force Logout</button></form>
        </td>
      </tr>
      @endforeach
    </tbody>
  </table>
  <div style="margin-top:12px;">{{ $users->links() }}</div>
</div>
@endsection
