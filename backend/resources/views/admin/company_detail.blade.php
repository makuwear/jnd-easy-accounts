@extends('admin.layout')
@section('content')
<div class="card" style="margin-bottom:16px;">
  <h2 style="margin-top:0;">{{ $company->name }} ({{ $company->currency_code }} {{ $company->currency_symbol }})</h2>
  <p>Owner: {{ $company->owner?->email }} | Address: {{ $company->address }} {{ $company->city }} {{ $company->state }} | GSTIN: {{ $company->gstin_no }}</p>
  <a class="btn" href="{{ route('admin.companies.download_backup', $company->id) }}">Download Full JSON Backup</a>
</div>
<div class="card" style="margin-bottom:16px;">
  <h3>Ledgers ({{ $ledgers->count() }})</h3>
  <table><thead><tr><th>Name</th><th>Type</th><th>Mobile</th><th>Opening</th><th>Current</th></tr></thead><tbody>
    @foreach($ledgers as $l)
    <tr><td>{{ $l->name }}</td><td>{{ $l->is_group ? 'Group' : 'Ledger' }}</td><td>{{ $l->primary_mobile_no }}</td><td>{{ $l->opening_balance_currency1 }}</td><td>{{ $l->current_balance_currency1 }}</td></tr>
    @endforeach
  </tbody></table>
</div>
<div class="card">
  <h3>Recent Vouchers ({{ $vouchers->count() }})</h3>
  <table><thead><tr><th>Date</th><th>No</th><th>Type</th><th>Party</th><th>Amount</th><th>Freezed</th></tr></thead><tbody>
    @foreach($vouchers as $v)
    <tr><td>{{ $v->voucher_date?->format('Y-m-d') }}</td><td>{{ $v->voucher_number }}</td><td>{{ $v->type }}</td><td>{{ $v->partyLedger?->name }}</td><td>{{ $v->amount_currency1 }}</td><td>{{ $v->is_freeze ? 'Yes' : 'No' }}</td></tr>
    @endforeach
  </tbody></table>
</div>
@endsection
