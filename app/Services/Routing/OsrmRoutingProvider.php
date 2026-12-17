<?php

namespace App\Services\Routing;

use App\Enums\SportType;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Http;

/**
 * OSRM adapter. Routes follow the OpenStreetMap road network and no API key is
 * needed.
 *
 * OSRM has no round-trip feature and returns no elevation, so loops are built
 * from intermediate waypoints and ascent/descent stay null.
 *
 * OSRM serves one profile per instance, so cycling and walking use separate
 * base URLs. The public FOSSGIS servers are for light, fair use only; point the
 * URLs at a self-hosted OSRM for real traffic.
 */
class OsrmRoutingProvider implements RoutingProvider
{
    private const EARTH_RADIUS_M = 6371000.0;

    /** Roads are longer than the straight lines between waypoints. */
    private const DETOUR_FACTOR = 1.3;

    /** Accept a loop once it is this close to the requested length. */
    private const LENGTH_TOLERANCE = 0.12;

    public function __construct(
        private readonly string $bikeUrl,
        private readonly string $footUrl,
    ) {}

    public function between(SportType $sport, float $fromLat, float $fromLng, float $toLat, float $toLng): PlannedRoute
    {
        return $this->route($sport, [[$fromLat, $fromLng], [$toLat, $toLng]]);
    }

    public function loop(SportType $sport, float $lat, float $lng, int $lengthMeters, int $seed): PlannedRoute
    {
        // Different seeds fan the loop out in different directions.
        $heading = (($seed - 1) * 120.0) % 360;
        $side = $lengthMeters / (3 * self::DETOUR_FACTOR);

        $route = $this->loopOnce($sport, $lat, $lng, $side, $heading);

        $error = abs($route->distanceMeters - $lengthMeters) / $lengthMeters;
        if ($error > self::LENGTH_TOLERANCE && $route->distanceMeters > 0) {
            // One correction pass: scale the triangle by how far off we were.
            $side *= $lengthMeters / $route->distanceMeters;
            $route = $this->loopOnce($sport, $lat, $lng, $side, $heading);
        }

        return $route;
    }

    private function loopOnce(SportType $sport, float $lat, float $lng, float $side, float $heading): PlannedRoute
    {
        // Equilateral triangle: start, two corners 60 degrees apart, back to start.
        $a = $this->destination($lat, $lng, $heading, $side);
        $b = $this->destination($lat, $lng, $heading + 60, $side);

        return $this->route($sport, [[$lat, $lng], $a, $b, [$lat, $lng]]);
    }

    /**
     * @param  list<array{0: float, 1: float}>  $points  [lat, lng] waypoints in order
     */
    private function route(SportType $sport, array $points): PlannedRoute
    {
        $base = rtrim($sport === SportType::Cycling ? $this->bikeUrl : $this->footUrl, '/');
        if ($base === '') {
            throw RoutingUnavailableException::notConfigured();
        }

        // OSRM wants lng,lat. The profile segment is ignored by the server.
        $coordinates = implode(';', array_map(
            fn (array $p): string => $p[1].','.$p[0],
            $points,
        ));

        try {
            $response = Http::withUserAgent(config('app.name', 'KineTrax').' routing client')
                ->acceptJson()
                ->timeout(20)
                ->get("{$base}/route/v1/driving/{$coordinates}", [
                    'overview' => 'full',
                    'geometries' => 'geojson',
                    'steps' => 'false',
                    'alternatives' => 'false',
                ]);
        } catch (ConnectionException) {
            throw RoutingUnavailableException::failed('connection error');
        }

        if ($response->failed()) {
            // NoRoute / NoSegment come back as 400; do not leak the body.
            throw RoutingUnavailableException::failed("HTTP {$response->status()}");
        }

        return $this->parse($response->json() ?? []);
    }

    /**
     * @param  array<string, mixed>  $payload
     */
    private function parse(array $payload): PlannedRoute
    {
        $route = $payload['routes'][0] ?? null;
        $coordinates = $route['geometry']['coordinates'] ?? null;

        if (($payload['code'] ?? null) !== 'Ok' || ! is_array($coordinates) || count($coordinates) < 2) {
            throw RoutingUnavailableException::failed('no route found');
        }

        $geometry = [];
        foreach ($coordinates as $c) {
            // GeoJSON order is [lng, lat].
            $geometry[] = [(float) $c[1], (float) $c[0]];
        }

        return new PlannedRoute(
            geometry: $geometry,
            distanceMeters: (float) ($route['distance'] ?? 0),
            durationSeconds: (int) round((float) ($route['duration'] ?? 0)),
        );
    }

    /**
     * Point at a distance and bearing from a start (great-circle).
     *
     * @return array{0: float, 1: float}
     */
    private function destination(float $lat, float $lng, float $bearingDegrees, float $meters): array
    {
        $angular = $meters / self::EARTH_RADIUS_M;
        $bearing = deg2rad($bearingDegrees);
        $lat1 = deg2rad($lat);
        $lng1 = deg2rad($lng);

        $lat2 = asin(sin($lat1) * cos($angular) + cos($lat1) * sin($angular) * cos($bearing));
        $lng2 = $lng1 + atan2(
            sin($bearing) * sin($angular) * cos($lat1),
            cos($angular) - sin($lat1) * sin($lat2),
        );

        return [rad2deg($lat2), rad2deg($lng2)];
    }
}
