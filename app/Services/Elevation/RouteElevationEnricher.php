<?php

namespace App\Services\Elevation;

use App\Services\Routing\PlannedRoute;
use Illuminate\Support\Facades\Log;

/**
 * Adds ascent, descent and an elevation profile to routes that lack them.
 *
 * Elevation is a nice-to-have: if the elevation service fails the route is
 * returned unchanged instead of failing the whole request.
 */
class RouteElevationEnricher
{
    /** Profile resolution; also the most one elevation request can carry. */
    private const SAMPLES = OpenMeteoElevationProvider::MAX_POINTS;

    /** Height changes smaller than this (meters) count as terrain noise. */
    private const NOISE_THRESHOLD = 3.0;

    public function __construct(private readonly ElevationProvider $elevation) {}

    public function enrich(PlannedRoute $route): PlannedRoute
    {
        if ($route->hasElevation()) {
            return $route;
        }

        $indexes = $this->sampleIndexes($route->geometry);
        $distances = $this->cumulativeDistances($route->geometry);

        // Engines that already return heights per vertex need no extra request.
        $fromEngine = $this->heightsFromRoute($route, $indexes);

        try {
            $heights = $fromEngine ?? $this->elevation->elevations(
                array_map(fn (int $i): array => $route->geometry[$i], $indexes),
            );
        } catch (ElevationUnavailableException $e) {
            Log::warning('Route elevation unavailable', ['reason' => $e->getMessage()]);

            return $route;
        }

        $smoothed = $this->smooth($heights);
        [$ascent, $descent] = $this->climb($smoothed);

        $profile = [];
        foreach ($indexes as $k => $i) {
            $profile[] = [$distances[$i], $smoothed[$k]];
        }

        return $route->withElevation($ascent, $descent, $profile);
    }

    /**
     * Vertex indexes spaced evenly by distance along the route.
     *
     * @param  list<array{0: float, 1: float}>  $geometry
     * @return list<int>
     */
    private function sampleIndexes(array $geometry): array
    {
        $count = count($geometry);
        if ($count <= self::SAMPLES) {
            return range(0, $count - 1);
        }

        $distances = $this->cumulativeDistances($geometry);
        $total = $distances[$count - 1];
        if ($total <= 0) {
            return [0, $count - 1];
        }

        $indexes = [0];
        $i = 0;
        for ($k = 1; $k < self::SAMPLES - 1; $k++) {
            $target = $total * $k / (self::SAMPLES - 1);
            while ($i < $count - 1 && $distances[$i] < $target) {
                $i++;
            }
            if ($i > end($indexes)) {
                $indexes[] = $i;
            }
        }
        $indexes[] = $count - 1;

        return $indexes;
    }

    /**
     * @param  list<array{0: float, 1: float}>  $geometry
     * @return list<float>
     */
    private function cumulativeDistances(array $geometry): array
    {
        $distances = [0.0];
        for ($i = 1, $n = count($geometry); $i < $n; $i++) {
            $distances[] = $distances[$i - 1] + $this->haversine($geometry[$i - 1], $geometry[$i]);
        }

        return $distances;
    }

    /**
     * @param  list<int>  $indexes
     * @return list<float>|null
     */
    private function heightsFromRoute(PlannedRoute $route, array $indexes): ?array
    {
        if (count($route->elevations) !== count($route->geometry)) {
            return null;
        }

        $heights = [];
        foreach ($indexes as $i) {
            if ($route->elevations[$i] === null) {
                return null;
            }
            $heights[] = $route->elevations[$i];
        }

        return $heights;
    }

    /**
     * 3-point moving average to calm the whole-meter rounding of the terrain model.
     *
     * @param  list<float>  $heights
     * @return list<float>
     */
    private function smooth(array $heights): array
    {
        $n = count($heights);
        $out = [];
        for ($i = 0; $i < $n; $i++) {
            $window = array_slice($heights, max(0, $i - 1), min($n, $i + 2) - max(0, $i - 1));
            $out[] = array_sum($window) / count($window);
        }

        return $out;
    }

    /**
     * Total climb and descent, ignoring changes below the noise threshold.
     *
     * @param  list<float>  $heights
     * @return array{0: float, 1: float}
     */
    private function climb(array $heights): array
    {
        $ascent = 0.0;
        $descent = 0.0;
        $reference = $heights[0] ?? 0.0;

        foreach ($heights as $h) {
            $delta = $h - $reference;
            if ($delta >= self::NOISE_THRESHOLD) {
                $ascent += $delta;
                $reference = $h;
            } elseif ($delta <= -self::NOISE_THRESHOLD) {
                $descent += -$delta;
                $reference = $h;
            }
        }

        return [$ascent, $descent];
    }

    /**
     * @param  array{0: float, 1: float}  $a
     * @param  array{0: float, 1: float}  $b
     */
    private function haversine(array $a, array $b): float
    {
        $dLat = deg2rad($b[0] - $a[0]);
        $dLng = deg2rad($b[1] - $a[1]);
        $h = sin($dLat / 2) ** 2 + cos(deg2rad($a[0])) * cos(deg2rad($b[0])) * sin($dLng / 2) ** 2;

        return 2 * 6371000.0 * asin(sqrt($h));
    }
}
