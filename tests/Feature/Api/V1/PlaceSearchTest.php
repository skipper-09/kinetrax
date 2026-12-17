<?php

use App\Models\User;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\RateLimiter;
use Laravel\Sanctum\Sanctum;

beforeEach(function () {
    Cache::flush();
    RateLimiter::clear('place-search');
    config()->set('services.geocoding.url', 'https://nominatim.test/search');
    config()->set('services.geocoding.country_codes', 'id');
});

function nominatimRows(): array
{
    return [
        [
            'lat' => '-6.1754024',
            'lon' => '106.8271692',
            'name' => 'Monumen Nasional',
            'display_name' => 'Monumen Nasional, Jalan Medan Merdeka Utara, Gambir, Jakarta Pusat',
            'type' => 'monument',
        ],
        [
            'lat' => '-6.1761771',
            'lon' => '106.8228869',
            'name' => '',
            'display_name' => 'Halte Monas, Jalan Medan Merdeka Barat, Jakarta Pusat',
            'type' => 'bus_stop',
        ],
    ];
}

it('requires authentication', function () {
    $this->getJson(route('api.v1.places.search', ['q' => 'monas']))->assertUnauthorized();
});

it('returns places with coordinates in the right order', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['nominatim.test/*' => Http::response(nominatimRows())]);

    $this->getJson(route('api.v1.places.search', ['q' => 'Monas Jakarta']))
        ->assertOk()
        ->assertJsonCount(2, 'data')
        ->assertJsonPath('data.0.name', 'Monumen Nasional')
        ->assertJsonPath('data.0.address', 'Jalan Medan Merdeka Utara, Gambir, Jakarta Pusat')
        ->assertJsonPath('data.0.lat', -6.1754024)
        ->assertJsonPath('data.0.lng', 106.8271692)
        ->assertJsonPath('data.0.type', 'monument')
        // No name field: falls back to the first part of the address.
        ->assertJsonPath('data.1.name', 'Halte Monas');
});

it('identifies itself and limits the search to the configured country', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['nominatim.test/*' => Http::response(nominatimRows())]);

    $this->getJson(route('api.v1.places.search', ['q' => 'monas']))->assertOk();

    Http::assertSent(function (Request $r) {
        return $r['q'] === 'monas'
            && $r['countrycodes'] === 'id'
            && $r['format'] === 'jsonv2'
            && ! empty($r->header('User-Agent')[0]);
    });
});

it('caches repeated searches so the public server is not hammered', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['nominatim.test/*' => Http::response(nominatimRows())]);

    $this->getJson(route('api.v1.places.search', ['q' => 'Monas']))->assertOk();
    $this->getJson(route('api.v1.places.search', ['q' => '  monas ']))->assertOk();

    Http::assertSentCount(1);
});

it('returns an empty list when nothing matches', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['nominatim.test/*' => Http::response([])]);

    $this->getJson(route('api.v1.places.search', ['q' => 'zzzzzz']))
        ->assertOk()
        ->assertJsonPath('data', []);
});

it('answers 503 without leaking details when the search service fails', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['nominatim.test/*' => Http::response('secret-internal', 500)]);

    $response = $this->getJson(route('api.v1.places.search', ['q' => 'monas']));

    $response->assertStatus(503)->assertJsonStructure(['message']);
    expect($response->getContent())->not->toContain('secret-internal');
});

it('skips malformed rows instead of failing', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['nominatim.test/*' => Http::response([['display_name' => 'no coordinates'], ...nominatimRows()])]);

    $this->getJson(route('api.v1.places.search', ['q' => 'monas']))
        ->assertOk()
        ->assertJsonCount(2, 'data');
});

it('validates the query', function () {
    Sanctum::actingAs(User::factory()->create());

    $this->getJson(route('api.v1.places.search'))->assertUnprocessable()->assertJsonValidationErrors('q');
    $this->getJson(route('api.v1.places.search', ['q' => 'a']))->assertUnprocessable();
    $this->getJson(route('api.v1.places.search', ['q' => str_repeat('x', 101)]))->assertUnprocessable();
});

it('throttles searches per user', function () {
    Sanctum::actingAs(User::factory()->create());
    Http::fake(['nominatim.test/*' => Http::response([])]);

    for ($i = 0; $i < 20; $i++) {
        $this->getJson(route('api.v1.places.search', ['q' => "place $i"]))->assertOk();
    }

    $this->getJson(route('api.v1.places.search', ['q' => 'one more']))->assertStatus(429);
});
