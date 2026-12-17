<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\SportType;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Routes\RouteSuggestionRequest;
use App\Services\Elevation\RouteElevationEnricher;
use App\Services\Routing\PlannedRoute;
use App\Services\Routing\RoutingProvider;
use App\Services\Routing\RoutingUnavailableException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Log;

class RouteSuggestionController extends Controller
{
    /**
     * How many different loops to offer for one request.
     */
    private const LOOP_VARIANTS = 3;

    private const CACHE_SECONDS = 600;

    public function __invoke(RouteSuggestionRequest $request, RoutingProvider $routing, RouteElevationEnricher $elevation): JsonResponse
    {
        $sport = SportType::from($request->string('sport')->toString());
        $startLat = round($request->float('start.lat'), 5);
        $startLng = round($request->float('start.lng'), 5);

        $key = 'route-suggestions:'.md5(serialize($request->validated()));

        try {
            $routes = Cache::remember($key, self::CACHE_SECONDS, function () use ($request, $routing, $elevation, $sport, $startLat, $startLng): array {
                $routes = $request->filled('end')
                    ? [$routing->between(
                        $sport,
                        $startLat,
                        $startLng,
                        $request->float('end.lat'),
                        $request->float('end.lng'),
                    )]
                    : $this->loops($routing, $sport, $startLat, $startLng, (int) round($request->float('distance_km') * 1000));

                // Cached together with the routes, so elevation is fetched once.
                return config('services.elevation.enabled')
                    ? array_map($elevation->enrich(...), $routes)
                    : $routes;
            });
        } catch (RoutingUnavailableException $e) {
            Log::warning('Route suggestion failed', ['reason' => $e->getMessage()]);

            return response()->json(
                ['message' => 'Layanan rute sedang tidak tersedia. Coba lagi nanti.'],
                Response::HTTP_SERVICE_UNAVAILABLE,
            );
        }

        return response()->json([
            // Honest labelling: these come from the routing engine, not from
            // community popularity data (which we do not have).
            'source' => 'routing',
            'data' => array_map(fn (PlannedRoute $r): array => $r->toArray(), $routes),
        ]);
    }

    /**
     * Distinct loops; keeps whatever succeeded if some variants fail.
     *
     * @return list<PlannedRoute>
     */
    private function loops(RoutingProvider $routing, SportType $sport, float $lat, float $lng, int $lengthMeters): array
    {
        $routes = [];
        $lastError = null;

        for ($seed = 1; $seed <= self::LOOP_VARIANTS; $seed++) {
            try {
                $routes[] = $routing->loop($sport, $lat, $lng, $lengthMeters, $seed);
            } catch (RoutingUnavailableException $e) {
                $lastError = $e;
            }
        }

        if ($routes === [] && $lastError !== null) {
            throw $lastError;
        }

        return $routes;
    }
}
