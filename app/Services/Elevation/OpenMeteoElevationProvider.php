<?php

namespace App\Services\Elevation;

use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Http;

/**
 * Open-Meteo elevation API: free for non-commercial use and needs no key.
 * Heights come from a ~90 m terrain model, rounded to whole meters, so they are
 * estimates. Commercial use requires a paid Open-Meteo plan.
 */
class OpenMeteoElevationProvider implements ElevationProvider
{
    /** Hard limit of the API per request. */
    public const MAX_POINTS = 100;

    public function __construct(private readonly string $url) {}

    public function elevations(array $points): array
    {
        if ($points === []) {
            return [];
        }

        if (count($points) > self::MAX_POINTS) {
            throw ElevationUnavailableException::failed('too many points');
        }

        try {
            $response = Http::withUserAgent(config('app.name', 'KineTrax').' elevation client')
                ->acceptJson()
                ->timeout(10)
                ->get($this->url, [
                    'latitude' => implode(',', array_map(fn (array $p): string => (string) round($p[0], 5), $points)),
                    'longitude' => implode(',', array_map(fn (array $p): string => (string) round($p[1], 5), $points)),
                ]);
        } catch (ConnectionException) {
            throw ElevationUnavailableException::failed('connection error');
        }

        if ($response->failed()) {
            throw ElevationUnavailableException::failed("HTTP {$response->status()}");
        }

        $elevation = $response->json('elevation');

        if (! is_array($elevation) || count($elevation) !== count($points)) {
            throw ElevationUnavailableException::failed('unexpected response');
        }

        return array_map(floatval(...), array_values($elevation));
    }
}
