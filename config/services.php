<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Third Party Services
    |--------------------------------------------------------------------------
    |
    | This file is for storing the credentials for third party services such
    | as Resend, Postmark, AWS, and more. This file provides the de facto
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

    'routing' => [
        // 'osrm' needs no API key; 'openrouteservice' adds elevation and native round trips.
        'driver' => env('ROUTING_DRIVER', 'osrm'),
    ],

    'geocoding' => [
        // Public Nominatim: light use only. Point at your own instance for real traffic.
        'url' => env('NOMINATIM_URL', 'https://nominatim.openstreetmap.org/search'),
        'country_codes' => env('GEOCODING_COUNTRY_CODES', 'id'),
    ],

    'elevation' => [
        // Free and keyless for non-commercial use; set ELEVATION_ENABLED=false to turn it off.
        'enabled' => env('ELEVATION_ENABLED', true),
        'url' => env('ELEVATION_URL', 'https://api.open-meteo.com/v1/elevation'),
    ],

    'osrm' => [
        // Public FOSSGIS servers: fair use only. Point these at a self-hosted OSRM for real traffic.
        'bike_url' => env('OSRM_BIKE_URL', 'https://routing.openstreetmap.de/routed-bike'),
        'foot_url' => env('OSRM_FOOT_URL', 'https://routing.openstreetmap.de/routed-foot'),
    ],

    'openrouteservice' => [
        'key' => env('OPENROUTESERVICE_API_KEY'),
        'base_url' => env('OPENROUTESERVICE_BASE_URL', 'https://api.openrouteservice.org'),
    ],

    'slack' => [
        'notifications' => [
            'bot_user_oauth_token' => env('SLACK_BOT_USER_OAUTH_TOKEN'),
            'channel' => env('SLACK_BOT_USER_DEFAULT_CHANNEL'),
        ],
    ],

];
