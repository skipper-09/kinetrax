<?php

use App\Models\User;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\RateLimiter;
use Laravel\Sanctum\Sanctum;

beforeEach(function () {
    Cache::flush();
    RateLimiter::clear('route-planning');
    config()->set('services.routing.driver', 'osrm');
    config()->set('services.elevation.enabled', false);
    config()->set('services.osrm.bike_url', 'https://osrm.test/routed-bike');
    config()->set('services.osrm.foot_url', 'https://osrm.test/routed-foot');
});

function osrmResponse(float $distance = 20000.0, float $duration = 3600.0): array
{
    return [
        'code' => 'Ok',
        'routes' => [[
            'distance' => $distance,
            'duration' => $duration,
            'geometry' => [
                'type' => 'LineString',
                // GeoJSON order: [lng, lat]
                'coordinates' => [[106.80, -6.20], [106.81, -6.21], [106.80, -6.20]],
            ],
        ]],
    ];
}

/**
 * Waypoints of an OSRM request as [lat, lng] pairs.
 *
 * @return list<array{0: float, 1: float}>
 */
function waypoints(Request $request): array
{
    preg_match('#/route/v1/driving/([^?]+)#', $request->url(), $m);

    return array_map(
        fn (string $pair): array => array_map('floatval', array_reverse(explode(',', $pair))),
        explode(';', urldecode($m[1])),
    );
}

function osrmPayload(array $overrides = []): array
{
    return array_merge([
        'sport' => 'cycling',
        'start' => ['lat' => -6.2, 'lng' => 106.8],
        'distance_km' => 20,
    ], $overrides);
}

it('plans a cycling route on the bike server without any API key', function () {
    Sanctum::actingAs(User::factory()->create());
    config()->set('services.openrouteservice.key', null);
    Http::fake(['*' => Http::response(osrmResponse(5000.0, 1200.0))]);

    $this->postJson(route('api.v1.routes.suggestions'), [
        'sport' => 'cycling',
        'start' => ['lat' => -6.2088, 'lng' => 106.8456],
        'end' => ['lat' => -6.1754, 'lng' => 106.8230],
    ])->assertOk()
        ->assertJsonPath('source', 'routing')
        ->assertJsonCount(1, 'data')
        ->assertJsonPath('data.0.distance_m', 5000)
        ->assertJsonPath('data.0.duration_s', 1200)
        ->assertJsonPath('data.0.ascent_m', null)
        // lat/lng must not be swapped
        ->assertJsonPath('data.0.geometry.1.lat', -6.21)
        ->assertJsonPath('data.0.geometry.1.lng', 106.81);

    Http::assertSent(function (Request $r) {
        return str_starts_with($r->url(), 'https://osrm.test/routed-bike/route/v1/driving/106.8456,-6.2088;106.823,-6.1754')
            && $r['geometries'] === 'geojson'
            && $r['overview'] === 'full';
    });
});

it('uses the foot server for running, walking and hiking', function (string $sport) {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['*' => Http::response(osrmResponse(5000.0))]);

    $this->postJson(route('api.v1.routes.suggestions'), [
        'sport' => $sport,
        'start' => ['lat' => -6.2, 'lng' => 106.8],
        'end' => ['lat' => -6.25, 'lng' => 106.85],
    ])->assertOk();

    Http::assertSent(fn (Request $r) => str_contains($r->url(), '/routed-foot/'));
    Http::assertNotSent(fn (Request $r) => str_contains($r->url(), '/routed-bike/'));
})->with(['running', 'walking', 'hiking']);

it('builds a loop that starts and ends at the chosen point', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['*' => Http::response(osrmResponse(20500.0))]);

    $this->postJson(route('api.v1.routes.suggestions'), osrmPayload())
        ->assertOk()
        ->assertJsonCount(3, 'data');

    // Close to the target length: one request per variant, no correction pass.
    Http::assertSentCount(3);
    Http::assertSent(function (Request $r) {
        $points = waypoints($r);

        return count($points) === 4
            && $points[0] === [-6.2, 106.8]
            && $points[3] === [-6.2, 106.8];
    });
});

it('gives each variant a different direction', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['*' => Http::response(osrmResponse(20000.0))]);

    $this->postJson(route('api.v1.routes.suggestions'), osrmPayload())->assertOk();

    $firstCorners = collect(Http::recorded())
        ->map(fn ($pair) => waypoints($pair[0])[1])
        ->map(fn (array $p) => round($p[0], 4).','.round($p[1], 4))
        ->unique();

    expect($firstCorners)->toHaveCount(3);
});

it('corrects a loop that comes out too short by growing the triangle', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['*' => Http::sequence()
        ->push(osrmResponse(10000.0)) // variant 1, too short
        ->push(osrmResponse(20000.0)) // variant 1, corrected
        ->push(osrmResponse(20000.0))
        ->push(osrmResponse(20000.0))]);

    $this->postJson(route('api.v1.routes.suggestions'), osrmPayload(['sport' => 'cycling']))->assertOk();

    $recorded = collect(Http::recorded());
    $span = fn (Request $r): float => abs(waypoints($r)[1][0] - waypoints($r)[0][0])
        + abs(waypoints($r)[1][1] - waypoints($r)[0][1]);

    // The correction pass spends one extra request and uses a larger triangle.
    expect($recorded)->toHaveCount(4)
        ->and($span($recorded[1][0]))->toBeGreaterThan($span($recorded[0][0]) * 1.5);
});

it('answers 503 without leaking details when OSRM finds no route', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['*' => Http::response(['code' => 'NoSegment', 'message' => 'secret-internal'], 400)]);

    $response = $this->postJson(route('api.v1.routes.suggestions'), osrmPayload());

    $response->assertStatus(503)->assertJsonStructure(['message']);
    expect($response->getContent())->not->toContain('secret-internal');
});

it('answers 503 when the routing server cannot be reached', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['*' => fn () => throw new ConnectionException('timeout')]);

    $this->postJson(route('api.v1.routes.suggestions'), osrmPayload())->assertStatus(503);
});

it('treats an Ok response without geometry as a failure', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['*' => Http::response(['code' => 'Ok', 'routes' => []])]);

    $this->postJson(route('api.v1.routes.suggestions'), osrmPayload())->assertStatus(503);
});
