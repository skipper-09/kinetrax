<?php

namespace App\Services\Routing;

use App\Enums\SportType;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\PendingRequest;
use Illuminate\Support\Facades\Http;

/**
 * OpenRouteService adapter. The API key lives only on the server.
 */
class OpenRouteServiceProvider implements RoutingProvider
{
    public function __construct(
        private readonly ?string $apiKey,
        private readonly string $baseUrl = 'https://api.openrouteservice.org',
    ) {}

    public function loop(SportType $sport, float $lat, float $lng, int $lengthMeters, int $seed): PlannedRoute
    {
        return $this->request($sport, [
            'coordinates' => [[$lng, $lat]],
            'elevation' => true,
            'options' => [
                'round_trip' => [
                    'length' => $lengthMeters,
                    'points' => 3,
                    'seed' => $seed,
                ],
            ],
        ]);
    }

    public function between(SportType $sport, float $fromLat, float $fromLng, float $toLat, float $toLng): PlannedRoute
    {
        return $this->request($sport, [
            'coordinates' => [[$fromLng, $fromLat], [$toLng, $toLat]],
            'elevation' => true,
        ]);
    }

    /**
     * @param  array<string, mixed>  $body
     */
    private function request(SportType $sport, array $body): PlannedRoute
    {
        if (blank($this->apiKey)) {
            throw RoutingUnavailableException::notConfigured();
        }

        $profile = $sport->openRouteServiceProfile();

        try {
            $response = $this->client()->post("/v2/directions/{$profile}/geojson", $body);
        } catch (ConnectionException $e) {
            throw RoutingUnavailableException::failed('connection error');
        }

        if ($response->failed()) {
            // Do not leak the provider's body (may echo the key or internals).
            throw RoutingUnavailableException::failed("HTTP {$response->status()}");
        }

        return $this->parse($response->json() ?? []);
    }

    private function client(): PendingRequest
    {
        return Http::baseUrl($this->baseUrl)
            ->withHeaders(['Authorization' => $this->apiKey])
            ->acceptJson()
            ->timeout(20);
    }

    /**
     * @param  array<string, mixed>  $payload  GeoJSON FeatureCollection
     */
    private function parse(array $payload): PlannedRoute
    {
        $feature = $payload['features'][0] ?? null;
        $coordinates = $feature['geometry']['coordinates'] ?? null;
        $summary = $feature['properties']['summary'] ?? null;

        if (! is_array($coordinates) || count($coordinates) < 2 || ! is_array($summary)) {
            throw RoutingUnavailableException::failed('unexpected response');
        }

        $geometry = [];
        $elevations = [];
        foreach ($coordinates as $c) {
            // GeoJSON order is [lng, lat, (elevation)].
            $geometry[] = [(float) $c[1], (float) $c[0]];
            $elevations[] = isset($c[2]) ? (float) $c[2] : null;
        }

        $properties = $feature['properties'];

        return new PlannedRoute(
            geometry: $geometry,
            distanceMeters: (float) ($summary['distance'] ?? 0),
            durationSeconds: (int) round((float) ($summary['duration'] ?? 0)),
            ascentMeters: isset($properties['ascent']) ? (float) $properties['ascent'] : null,
            descentMeters: isset($properties['descent']) ? (float) $properties['descent'] : null,
            elevations: $elevations,
        );
    }
}
