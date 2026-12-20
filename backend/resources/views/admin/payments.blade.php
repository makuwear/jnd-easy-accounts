@extends('admin.layout')
@section('content')
<div class="card">
  <div style="display:flex;justify-content:space-between;align-items:center;">
    <h2 style="margin-top:0;">Payment Gateway Transactions</h2>
    <a class="btn" href="{{ route('admin.payments.export') }}">Export CSV</a>
  </div>
  <table>
    <thead><tr><th>ID</th><th>User</th><th>Order ID</th><th>Payment ID</th><th>Amount</th><th>Status</th><th>Method</th><th>Time</th></tr></thead>
    <tbody>
      @foreach($payments as $p)
      <tr>
        <td>{{ $p->id }}</td>
        <td>{{ $p->user?->email ?? '-' }}</td>
        <td>{{ $p->gateway_order_id }}</td>
        <td>{{ $p->gateway_payment_id }}</td>
        <td>{{ $p->currency }} {{ $p->amount }}</td>
        <td>{{ $p->status }}</td>
        <td>{{ $p->method }}</td>
        <td>{{ $p->created_at }}</td>
      </tr>
      @endforeach
    </tbody>
  </table>
  <div style="margin-top:12px;">{{ $payments->links() }}</div>
</div>
@endsection
