@extends('admin.layout')
@section('content')
<div class="card">
  <h2 style="margin-top:0;">Global ISO 4217 Currency Master ({{ $currencies->count() }})</h2>
  <table>
    <thead><tr><th>Code</th><th>Symbol</th><th>Currency Name</th><th>Country / Region</th><th>Precision</th></tr></thead>
    <tbody>
      @foreach($currencies as $c)
      <tr><td><strong>{{ $c->code }}</strong></td><td>{{ $c->symbol }}</td><td>{{ $c->name }}</td><td>{{ $c->country }}</td><td>{{ $c->decimal_precision }}</td></tr>
      @endforeach
    </tbody>
  </table>
</div>
@endsection
