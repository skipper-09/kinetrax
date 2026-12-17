<?php

namespace App\Services\Geocoding;

use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Http;

/**
 * Nominatim (OpenStreetMap) adapter.
 *
 * The public server allows light use only: at most one request per second, a
 * real User-Agent, and no search-as-you-type. Callers must cache results and
 * search on submit. Point NOMINATIM_URL at your own instance for real traffic.
 */
class NominatimPlaceSearch implements PlaceSearchProvider
{
    public function __construct(
        private readonly string $url,
        private readonly ?string $countryCodes = null,
    ) {}

    public function search(string $query, int $limit = 6): array
    {
        try {
            $response = Http::withUserAgent(config('app.name', 'KineTrax').' place search')
                ->acceptJson()
                ->timeout(10)
                ->get($this->url, array_filter([
                    'q' => $query,
                    'format' => 'jsonv2',
                    'limit' => $limit,
                    'accept-language' => 'id',
                    'countrycodes' => $this->countryCodes,
                ]));
        } catch (ConnectionException) {
            throw PlaceSearchUnavailableException::failed('connection error');
        }

        if ($response->failed()) {
            throw PlaceSearchUnavailableException::failed("HTTP {$response->status()}");
        }

        $rows = $response->json();
        if (! is_array($rows)) {
            throw PlaceSearchUnavailableException::failed('unexpected response');
        }

        $places = [];
        foreach ($rows as $row) {
            if (! isset($row['lat'], $row['lon'], $row['display_name'])) {
                continue;
            }

            // "Monumen Nasional, Jalan Medan Merdeka, ..." -> name + the rest.
            $parts = array_map('trim', explode(',', (string) $row['display_name'], 2));

            $places[] = new Place(
                name: $row['name'] ?? '' ?: $parts[0],
                address: $parts[1] ?? '',
                lat: (float) $row['lat'],
                lng: (float) $row['lon'],
                type: (string) ($row['type'] ?? 'place'),
            );
        }

        return $places;
    }
}
