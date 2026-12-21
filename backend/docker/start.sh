#!/usr/bin/env bash
set -e

if [ -z "$APP_KEY" ]; then
  export APP_KEY=$(php artisan key:generate --show --no-interaction)
fi

php artisan config:clear
php artisan migrate --force
php artisan db:seed --force
php artisan route:cache
php artisan view:cache

PORT=${PORT:-10000}
echo "Starting JND Easy Accounts API & Super Admin on port $PORT..."
php artisan serve --host=0.0.0.0 --port="$PORT"
