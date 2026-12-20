<?php

return [
    'google_drive' => [
        'folder_id' => env('GOOGLE_DRIVE_FOLDER_ID', '1GDC96E51ANpWqKlVnDqVNveMGG2bM8mn'),
        'service_account_json' => env('GOOGLE_DRIVE_SERVICE_ACCOUNT_JSON'),
        'client_id' => env('GOOGLE_DRIVE_CLIENT_ID'),
        'client_secret' => env('GOOGLE_DRIVE_CLIENT_SECRET'),
        'refresh_token' => env('GOOGLE_DRIVE_REFRESH_TOKEN'),
    ],
    'razorpay' => [
        'key_id' => env('RAZORPAY_KEY_ID'),
        'key_secret' => env('RAZORPAY_KEY_SECRET'),
        'webhook_secret' => env('RAZORPAY_WEBHOOK_SECRET'),
    ],
    'super_admin' => [
        'email' => env('SUPER_ADMIN_EMAIL', 'ask.gunjmehta@gmail.com'),
        'password' => env('SUPER_ADMIN_PASSWORD', 'ChangeMe@12345'),
    ],
];
