<?php

use App\Models\User;
use App\Services\Elevation\ElevationProvider;
use App\Services\Elevation\RouteElevationEnricher;
use App\Services\Routing\PlannedRoute;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;

beforeEach(function () {
    Cache::flush();
    RateLimiter::clear('route-planning');
    config()->set('services.routing.driver', 'osrm');
    config()->set('services.osrm.bike_url', 'https://osrm.test/routed-bike');
    config()->set('services.elevation.enabled', true);
    config()->set('services.elevation.url', 'https://elevation.test/v1/elevation');
});

/** A straight route heading north: ~11 m per vertex. */
function straightRoute(int $vertices, float $lat = -6.2): array
{
    $coordinates = [];
    for ($i = 0; $i < $vertices; $i++) {
        $coordinates[] = [106.8, $lat + $i * 0.0001];
    }

    return $coordinates;
}

function osrmRoute(array $coordinates): array
{
    return ['code' => 'Ok', 'routes' => [[
        'distance' => 1000.0,
        'duration' => 300.0,
        'geometry' => ['type' => 'LineString', 'coordinates' => $coordinates],
    ]]];
}

/** Fakes both services; elevations follow $height(index of requested point). */
function fakeServices(array $osrm, Closure $height): void
{
    Http::fake([
        'osrm.test/*' => Http::response($osrm),
        'elevation.test/*' => function (Request $request) use ($height) {
            $count = count(explode(',', $request['latitude']));

            return Http::response(['elevation' => array_map($height, range(0, $count - 1))]);
        },
    ]);
}

function suggest(array $overrides = []): TestResponse
{
    return test()->postJson(route('api.v1.routes.suggestions'), array_merge([
        'sport' => 'cycling',
        'start' => ['lat' => -6.2, 'lng' => 106.8],
        'end' => ['lat' => -6.1, 'lng' => 106.8],
    ], $overrides));
}

it('adds ascent, descent and an elevation profile to a route', function () {
    Sanctum::actingAs(User::factory()->create());
    // Climb 50 m, then descend 20 m, across 100 sampled points.
    fakeServices(osrmRoute(straightRoute(300)), fn (int $i) => $i < 60 ? $i * (50 / 59) : 50 - ($i - 59) * (20 / 40));

    $route = suggest()->assertOk()->json('data.0');

    expect($route['ascent_m'])->toBeGreaterThan(40)->toBeLessThan(60)
        ->and($route['descent_m'])->toBeGreaterThan(10)->toBeLessThan(30)
        ->and($route['elevation_profile'])->toHaveCount(100);

    $distances = array_column($route['elevation_profile'], 'd');
    expect($distances[0])->toBe(0)
        ->and($distances)->toBe(collect($distances)->sort()->values()->all()); // monotonic
});

it('does not turn small terrain noise into fake climbing', function () {
    Sanctum::actingAs(User::factory()->create());
    // Flat ground that the terrain model rounds to 10 or 11 m.
    fakeServices(osrmRoute(straightRoute(200)), fn (int $i) => 10 + ($i % 2));

    $route = suggest()->assertOk()->json('data.0');

    expect($route['ascent_m'])->toBe(0)
        ->and($route['descent_m'])->toBe(0);
});

it('keeps each elevation request within the provider limit of 100 points', function () {
    Sanctum::actingAs(User::factory()->create());
    fakeServices(osrmRoute(straightRoute(2000)), fn (int $i) => $i);

    suggest()->assertOk();

    Http::assertSent(function (Request $r) {
        return ! str_contains($r->url(), 'elevation.test')
            || count(explode(',', $r['latitude'])) <= 100;
    });
});

it('still returns the route when the elevation service is down', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake([
        'osrm.test/*' => Http::response(osrmRoute(straightRoute(50))),
        'elevation.test/*' => Http::response(['error' => true], 500),
    ]);

    suggest()->assertOk()
        ->assertJsonPath('data.0.ascent_m', null)
        ->assertJsonPath('data.0.elevation_profile', []);
});

it('rejects a malformed elevation answer instead of inventing numbers', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake([
        'osrm.test/*' => Http::response(osrmRoute(straightRoute(50))),
        'elevation.test/*' => Http::response(['elevation' => [1, 2, 3]]), // wrong length
    ]);

    suggest()->assertOk()->assertJsonPath('data.0.ascent_m', null);
});

it('skips the elevation service when disabled', function () {
    Sanctum::actingAs(User::factory()->create());
    config()->set('services.elevation.enabled', false);
    Http::fake(['osrm.test/*' => Http::response(osrmRoute(straightRoute(50)))]);

    suggest()->assertOk()->assertJsonPath('data.0.ascent_m', null);

    Http::assertNotSent(fn (Request $r) => str_contains($r->url(), 'elevation.test'));
});

it('uses heights already returned by the routing engine without another request', function () {
    $geometry = array_map(fn (int $i): array => [-6.2 + $i * 0.0001, 106.8], range(0, 29));
    $route = new PlannedRoute(
        geometry: $geometry,
        distanceMeters: 330.0,
        durationSeconds: 60,
        elevations: array_map(fn (int $i): float => (float) $i, range(0, 29)),
    );

    $provider = Mockery::mock(ElevationProvider::class);
    $provider->shouldNotReceive('elevations');

    $enriched = (new RouteElevationEnricher($provider))->enrich($route);

    expect($enriched->ascentMeters)->toBeGreaterThan(20)
        ->and($enriched->profile)->toHaveCount(30);
});
