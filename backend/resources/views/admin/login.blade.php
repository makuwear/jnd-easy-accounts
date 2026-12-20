@extends('admin.layout')
@section('content')
<div class="card" style="max-width:420px;margin:40px auto;">
  <h2 style="margin-top:0;color:#0987a6;">Super Admin Login</h2>
  @if($errors->any())<p class="status-err">{{ $errors->first() }}</p>@endif
  <form method="POST" action="{{ route('admin.login.submit') }}">
    @csrf
    <div style="margin-bottom:12px;">
      <label>Email</label><br>
      <input type="email" name="email" required style="width:100%;padding:8px;box-sizing:border-box;">
    </div>
    <div style="margin-bottom:12px;">
      <label>Password</label><br>
      <input type="password" name="password" required style="width:100%;padding:8px;box-sizing:border-box;">
    </div>
    <button class="btn" type="submit" style="width:100%;">Sign In</button>
  </form>
</div>
@endsection
