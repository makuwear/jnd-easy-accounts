<?php

$pgsqlConfig = (static function (): array {
    $url = env('DATABASE_URL');
    $host = env('DB_HOST', '127.0.0.1');
    $port = env('DB_PORT', '5432');
    $database = env('DB_DATABASE', 'eazy_accounts');
    $username = env('DB_USERNAME', 'postgres');
    $password = env('DB_PASSWORD', '');
    $sslmode = env('DB_SSLMODE', 'require');

    if (is_string($url) && $url !== '') {
        $parts = parse_url($url);
        if (is_array($parts)) {
            $host = $parts['host'] ?? $host;
            $port = (string) ($parts['port'] ?? $port);
            if (! empty($parts['path'])) {
                $database = ltrim($parts['path'], '/');
            }
            if (isset($parts['user'])) {
                $username = rawurldecode($parts['user']);
            }
            if (isset($parts['pass'])) {
                $password = rawurldecode($parts['pass']);
            }
            if (! empty($parts['query'])) {
                parse_str($parts['query'], $query);
                if (! empty($query['sslmode']) && is_string($query['sslmode'])) {
                    $sslmode = $query['sslmode'];
                }
            }
        }
    }

    // Older libpq builds (such as @libphp/almalinux-9-v85) lack TLS SNI, so Neon
    // requires passing endpoint=<id> in password or connection options.
    if (is_string($host) && str_contains($host, '.neon.tech') && ! str_contains((string) $password, 'endpoint=')) {
        $firstLabel = explode('.', $host)[0];
        $endpoint = preg_replace('/-pooler$/', '', $firstLabel);
        $password = "endpoint={$endpoint};{$password}";
    }

    return [
        'driver' => 'pgsql',
        'url' => null,
        'host' => $host,
        'port' => $port,
        'database' => $database,
        'username' => $username,
        'password' => $password,
        'charset' => 'utf8',
        'prefix' => '',
        'prefix_indexes' => true,
        'search_path' => 'public',
        'sslmode' => $sslmode,
        'options' => extension_loaded('pdo_pgsql') ? [
            PDO::ATTR_EMULATE_PREPARES => true,
        ] : [],
    ];
})();

return [
    'default' => env('DB_CONNECTION', 'pgsql'),
    'connections' => [
        'pgsql' => $pgsqlConfig,
        'sqlite' => [
            'driver' => 'sqlite',
            'database' => env('DB_DATABASE', database_path('database.sqlite')),
            'prefix' => '',
            'foreign_key_constraints' => true,
        ],
    ],
    'migrations' => [
        'table' => 'migrations',
        'update_date_on_publish' => true,
    ],
];
