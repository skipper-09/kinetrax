<?php

namespace App\Services\Geocoding;

/**
 * Turns a text query into places. Swap the binding to change provider.
 */
interface PlaceSearchProvider
{
    /**
     * @return list<Place>
     *
     * @throws PlaceSearchUnavailableException
     */
    public function search(string $query, int $limit = 6): array;
}
