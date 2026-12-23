<?php

use App\Http\Middleware\ApiCallLoggerMiddleware;
use App\Http\Middleware\EnsureSuperAdmin;
use App\Http\Middleware\ResolveCompanyContext;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware) {
        $middleware->trustProxies(at: '*');
        $middleware->redirectGuestsTo(fn () => route('admin.login'));
        $middleware->append(ApiCallLoggerMiddleware::class);
        $middleware->alias([
            'super_admin' => EnsureSuperAdmin::class,
            'company.context' => ResolveCompanyContext::class,
        ]);
    })
    ->withExceptions(function (Exceptions $exceptions) {
        $exceptions->reportable(function (\Throwable $e) {
            if (request()) {
                $trace = collect($e->getTrace())->take(6)->map(fn ($t) => ($t['file'] ?? '?').':'.($t['line'] ?? '?').' '.($t['function'] ?? ''))->implode(' <- ');
                $prev = $e->getPrevious() ? ' | PREV: '.$e->getPrevious()->getMessage() : '';
                request()->attributes->set(
                    'exception_detail',
                    get_class($e).': '.$e->getMessage().$prev.' @ '.basename($e->getFile()).':'.$e->getLine().' || '.$trace
                );
            }
        });
    })->create();
