<?php

namespace App\Http\Middleware;

use App\Models\Company;
use App\Models\CompanyUser;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class ResolveCompanyContext
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();
        if (! $user || ! $user->is_active) {
            return response()->json(['message' => 'Account disabled or unauthenticated.'], 403);
        }

        $companyId = $request->header('X-Company-Id') ?? $request->route('companyId');
        if (! $companyId) {
            return response()->json(['message' => 'X-Company-Id header is required.'], 400);
        }

        $company = Company::where('id', $companyId)->where('is_deleted', false)->first();
        if (! $company) {
            return response()->json(['message' => 'Company not found.'], 404);
        }

        $isOwner = $company->user_id === $user->id;
        $isSharedUser = CompanyUser::where('company_id', $company->id)
            ->where(function ($q) use ($user) {
                $q->where('user_id', $user->id)->orWhere('email', $user->email);
            })
            ->where('is_active', true)
            ->exists();

        if (! $isOwner && ! $isSharedUser && ! $user->is_super_admin) {
            return response()->json(['message' => 'Unauthorized access to this company.'], 403);
        }

        $request->attributes->set('company', $company);

        return $next($request);
    }
}
