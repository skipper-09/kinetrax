<?php

namespace App\Services\Routing;

use App\Enums\SportType;

/**
 * Routing engine abstraction. The routing engine and the map tile server are
 * separate services; swap this binding to move to a self-hosted GraphHopper.
 */
interface RoutingProvider
{
    /**
     * A round trip starting and ending at the given point.
     *
     * @param  int  $seed  different seeds give different loops
     *
     * @throws RoutingUnavailableException
     */
    public function loop(SportType $sport, float $lat, float $lng, int $lengthMeters, int $seed): PlannedRoute;

    /**
     * The route between two points.
     *
     * @throws RoutingUnavailableException
     */
    public function between(SportType $sport, float $fromLat, float $fromLng, float $toLat, float $toLng): PlannedRoute;
}
