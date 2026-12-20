<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<style>
body { font-family: monospace; font-size: 11px; color: #000; }
.header { background: #0987a6; color: #fff; padding: 10px; }
table { width: 100%; border-collapse: collapse; margin-top: 10px; }
th { background: #01827b; color: #fff; padding: 5px; border: 1px solid #1B3280; text-align: left; }
td { padding: 5px; border: 1px solid #1B3280; }
</style>
</head>
<body>
<div class="header">
  <h2 style="margin:0">{{ $company->name }} — {{ $title }}</h2>
  <div>Generated: {{ now()->format('Y-m-d H:i') }}</div>
</div>
<table>
  <thead>
    <tr>@foreach($headers as $h)<th>{{ $h }}</th>@endforeach</tr>
  </thead>
  <tbody>
    @foreach($rows as $r)
      <tr>@foreach($r as $cell)<td>{{ $cell }}</td>@endforeach</tr>
    @endforeach
  </tbody>
</table>
</body>
</html>
