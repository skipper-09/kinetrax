<?php

namespace App\Services\Elevation;

/**
 * Source of terrain heights. Swap the binding to change provider.
 */
interface ElevationProvider
{
    /**
     * Heights in meters, one per point and in the same order.
     *
     * @param  list<array{0: float, 1: float}>  $points  [latitude, longitude]
     * @return list<float>
     *
     * @throws ElevationUnavailableException
     */
    public function elevations(array $points): array;
}
