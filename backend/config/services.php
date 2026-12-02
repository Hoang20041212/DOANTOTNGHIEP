<?php

return [

    'payment' => [
        'environment' => env('PAYMENT_ENVIRONMENT', 'sandbox'),
        'timeout_minutes' => (int) env('PAYMENT_TIMEOUT_MINUTES', 15),
        'frontend_return_url' => env('PAYMENT_FRONTEND_RETURN_URL', 'http://127.0.0.1:7358'),
    ],

    'momo' => [
        'partner_code' => env('MOMO_PARTNER_CODE'),
        'access_key' => env('MOMO_ACCESS_KEY'),
        'secret_key' => env('MOMO_SECRET_KEY'),
        'endpoint' => env('MOMO_ENDPOINT', 'https://test-payment.momo.vn/v2/gateway/api/create'),
        'return_url' => env('MOMO_RETURN_URL'),
        'ipn_url' => env('MOMO_IPN_URL'),
    ],

    'vnpay' => [
        'tmn_code' => env('VNPAY_TMN_CODE'),
        'hash_secret' => env('VNPAY_HASH_SECRET'),
        'payment_url' => env('VNPAY_PAYMENT_URL', 'https://sandbox.vnpayment.vn/paymentv2/vpcpay.html'),
        'return_url' => env('VNPAY_RETURN_URL'),
        'ipn_url' => env('VNPAY_IPN_URL'),
    ],
    'shipping' => [
        'provider' => env('SHIPPING_PROVIDER', 'local'),
        'webhook_secret' => env('SHIPPING_WEBHOOK_SECRET', env('SHIPPING_WEBHOOK_TOKEN')),
        'local' => [
            'standard' => ['name' => 'Tiêu chuẩn', 'fee' => (int) env('LOCAL_SHIPPING_STANDARD_FEE', 30000), 'estimated_days' => '3-5'],
            'express' => ['name' => 'Nhanh', 'fee' => (int) env('LOCAL_SHIPPING_EXPRESS_FEE', 50000), 'estimated_days' => '1-2'],
        ],
    ],
    'ghn' => [
        'token' => env('GHN_TOKEN'),
        'shop_id' => env('GHN_SHOP_ID'),
        'endpoint' => env('GHN_ENDPOINT', 'https://dev-online-gateway.ghn.vn'),
    ],
    'fcm' => [
        'enabled' => (bool) env('FCM_ENABLED', false),
        'service_account' => env('FCM_SERVICE_ACCOUNT'),
    ],

    /*
    |--------------------------------------------------------------------------
    | Third Party Services
    |--------------------------------------------------------------------------
    |
    | This file is for storing the credentials for third party services such
    | as Mailgun, Postmark, AWS and more. This file provides the de facto
    | location for this type of information, allowing packages to have
    | a conventional file to locate the various service credentials.
    |
    */

    'postmark' => [
        'key' => env('POSTMARK_API_KEY'),
    ],

    'resend' => [
        'key' => env('RESEND_API_KEY'),
    ],

    'ses' => [
        'key' => env('AWS_ACCESS_KEY_ID'),
        'secret' => env('AWS_SECRET_ACCESS_KEY'),
        'region' => env('AWS_DEFAULT_REGION', 'us-east-1'),
    ],

    'slack' => [
        'notifications' => [
            'bot_user_oauth_token' => env('SLACK_BOT_USER_OAUTH_TOKEN'),
            'channel' => env('SLACK_BOT_USER_DEFAULT_CHANNEL'),
        ],
    ],

    'cloudinary' => [
        'cloud_name' => env('CLOUDINARY_CLOUD_NAME'),
        'api_key' => env('CLOUDINARY_API_KEY'),
        'api_secret' => env('CLOUDINARY_API_SECRET'),
        'folder' => env('CLOUDINARY_FOLDER', 'lume'),
        'ca_bundle' => env('CLOUDINARY_CA_BUNDLE'),
        'connect_timeout' => (int) env('CLOUDINARY_CONNECT_TIMEOUT', 10),
        'timeout' => (int) env('CLOUDINARY_TIMEOUT', 110),
        'retry_attempts' => (int) env('CLOUDINARY_RETRY_ATTEMPTS', 3),
        'retry_delay_ms' => (int) env('CLOUDINARY_RETRY_DELAY_MS', 300),
    ],

];
