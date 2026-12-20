<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<style>
body { font-family: monospace; font-size: 12px; color: #000; }
.header { background: #0987a6; color: #fff; padding: 12px; }
table { width: 100%; border-collapse: collapse; margin-top: 12px; }
th { background: #01827b; color: #fff; padding: 6px; border: 1px solid #1B3280; text-align: left; }
td { padding: 6px; border: 1px solid #1B3280; }
.right { text-align: right; }
</style>
</head>
<body>
<div class="header">
  <h2 style="margin:0">{{ $company->name }}</h2>
  <div>{{ $company->address }} {{ $company->city }} {{ $company->state }} | GSTIN: {{ $company->gstin_no }}</div>
</div>
<h3>{{ strtoupper($voucher->type) }} VOUCHER #{{ $voucher->voucher_number }}</h3>
<p><strong>Date:</strong> {{ $voucher->voucher_date?->format('Y-m-d') }} &nbsp;|&nbsp; <strong>Party:</strong> {{ $voucher->partyLedger?->name }}</p>
@if($voucher->items->count())
<table>
  <thead>
    <tr><th>Item</th><th class="right">Qty</th><th class="right">Rate</th><th class="right">Extra</th><th class="right">Total</th></tr>
  </thead>
  <tbody>
  @foreach($voucher->items as $item)
    <tr>
      <td>{{ $item->item_name }}</td>
      <td class="right">{{ number_format(abs($item->quantity), 3) }} {{ $item->unit_display_name }}</td>
      <td class="right">{{ number_format($item->rate1 * $multiplier, $company->decimal_precision) }}</td>
      <td class="right">{{ number_format($item->extra_charge_rate1 * $multiplier, $company->decimal_precision) }}</td>
      <td class="right">{{ $company->currency_symbol }} {{ number_format(abs($item->total1) * $multiplier, $company->decimal_precision) }}</td>
    </tr>
  @endforeach
  </tbody>
</table>
@endif
<h3 class="right">Total: {{ $company->currency_symbol }} {{ number_format($voucher->amount_currency1 * $multiplier, $company->decimal_precision) }}</h3>
@if($voucher->narration)<p><strong>Narration:</strong> {{ $voucher->narration }}</p>@endif
</body>
</html>
