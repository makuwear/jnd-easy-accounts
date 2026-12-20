@extends('admin.layout')
@section('content')
<div class="card">
  <h2 style="margin-top:0;">All Companies</h2>
  <table>
    <thead><tr><th>ID</th><th>Company</th><th>Owner</th><th>Currency</th><th>GSTIN</th><th>Mode</th><th>Actions</th></tr></thead>
    <tbody>
      @foreach($companies as $c)
      <tr>
        <td>{{ $c->id }}</td>
        <td>{{ $c->name }}</td>
        <td>{{ $c->owner?->email }}</td>
        <td>{{ $c->currency_code }} ({{ $c->currency_symbol }})</td>
        <td>{{ $c->gstin_no }}</td>
        <td>{{ $c->mode }}</td>
        <td style="display:flex;gap:6px;">
          <a class="btn" href="{{ route('admin.companies.show', $c->id) }}">Inspect Data</a>
          <form method="POST" action="{{ route('admin.companies.snapshot', $c->id) }}">@csrf<button class="btn" type="submit">Backup to Drive</button></form>
        </td>
      </tr>
      @endforeach
    </tbody>
  </table>
  <div style="margin-top:12px;">{{ $companies->links() }}</div>
</div>
@endsection
