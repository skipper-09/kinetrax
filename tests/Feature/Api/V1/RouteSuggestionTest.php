<?php

use App\Models\User;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\RateLimiter;
use Laravel\Sanctum\Sanctum;

beforeEach(function () {
    Cache::flush();
    RateLimiter::clear('route-planning');
    config()->set('services.routing.driver', 'openrouteservice');
    config()->set('services.elevation.enabled', false);
    config()->set('services.openrouteservice.key', 'test-key');
});

function orsResponse(float $distance = 20000.0): array
{
    return [
        'features' => [[
            'geometry' => [
                'type' => 'LineString',
                // GeoJSON order: [lng, lat, elevation]
                'coordinates' => [[106.80, -6.20, 10.0], [106.81, -6.21, 14.5], [106.80, -6.20, 10.0]],
            ],
            'properties' => [
                'summary' => ['distance' => $distance, 'duration' => 3600.4],
                'ascent' => 42.0,
                'descent' => 42.0,
            ],
        ]],
    ];
}

function loopPayload(array $overrides = []): array
{
    return array_merge([
        'sport' => 'cycling',
        'start' => ['lat' => -6.2, 'lng' => 106.8],
        'distance_km' => 20,
    ], $overrides);
}

it('requires authentication', function () {
    $this->postJson(route('api.v1.routes.suggestions'), loopPayload())->assertUnauthorized();
});

it('returns loop suggestions with converted coordinates and honest source label', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['*' => Http::response(orsResponse())]);

    $response = $this->postJson(route('api.v1.routes.suggestions'), loopPayload());

    $response->assertOk()
        ->assertJsonPath('source', 'routing')
        ->assertJsonCount(3, 'data')
        ->assertJsonPath('data.0.distance_m', 20000)
        ->assertJsonPath('data.0.duration_s', 3600)
        ->assertJsonPath('data.0.ascent_m', 42)
        // lat/lng must not be swapped
        ->assertJsonPath('data.0.geometry.1.lat', -6.21)
        ->assertJsonPath('data.0.geometry.1.lng', 106.81);
});

it('sends round trip options and the key to the provider', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['*' => Http::response(orsResponse())]);

    $this->postJson(route('api.v1.routes.suggestions'), loopPayload(['sport' => 'running']))->assertOk();

    Http::assertSent(function ($request) {
        return str_contains($request->url(), '/v2/directions/foot-walking/geojson')
            && $request->hasHeader('Authorization', 'test-key')
            && $request['coordinates'] === [[106.8, -6.2]]
            && $request['options']['round_trip']['length'] === 20000
            && $request['elevation'] === true;
    });
});

it('plans a point to point route when an end is given', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['*' => Http::response(orsResponse(5000.0))]);

    $this->postJson(route('api.v1.routes.suggestions'), [
        'sport' => 'hiking',
        'start' => ['lat' => -6.2, 'lng' => 106.8],
        'end' => ['lat' => -6.25, 'lng' => 106.85],
    ])->assertOk()->assertJsonCount(1, 'data');

    Http::assertSent(fn ($r) => str_contains($r->url(), 'foot-hiking')
        && count($r['coordinates']) === 2);
});

it('keeps successful variants when one fails', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['*' => Http::sequence()
        ->push(orsResponse())
        ->push(['error' => 'x'], 500)
        ->push(orsResponse())]);

    $this->postJson(route('api.v1.routes.suggestions'), loopPayload())
        ->assertOk()
        ->assertJsonCount(2, 'data');
});

it('answers 503 without leaking provider details when all variants fail', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['*' => Http::response(['error' => 'secret-internal-detail'], 500)]);

    $response = $this->postJson(route('api.v1.routes.suggestions'), loopPayload());

    $response->assertStatus(503)->assertJsonStructure(['message']);
    expect($response->getContent())->not->toContain('secret-internal-detail');
});

it('answers 503 when no API key is configured and never calls the provider', function () {
    Sanctum::actingAs(User::factory()->create());
    config()->set('services.openrouteservice.key', null);
    Http::fake();

    $this->postJson(route('api.v1.routes.suggestions'), loopPayload())->assertStatus(503);

    Http::assertNothingSent();
});

it('caches identical requests to protect provider quota', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['*' => Http::response(orsResponse())]);

    $this->postJson(route('api.v1.routes.suggestions'), loopPayload())->assertOk();
    $this->postJson(route('api.v1.routes.suggestions'), loopPayload())->assertOk();

    Http::assertSentCount(3); // one set of 3 variants, not 6
});

it('validates input', function () {
    Sanctum::actingAs(User::factory()->create());

    $this->postJson(route('api.v1.routes.suggestions'), [])
        ->assertUnprocessable()
        ->assertJsonValidationErrors(['sport', 'start']);

    $this->postJson(route('api.v1.routes.suggestions'), loopPayload(['distance_km' => 500]))
        ->assertUnprocessable()
        ->assertJsonValidationErrors(['distance_km']);

    $this->postJson(route('api.v1.routes.suggestions'), loopPayload(['sport' => 'swimming']))
        ->assertUnprocessable()
        ->assertJsonValidationErrors(['sport']);
});
