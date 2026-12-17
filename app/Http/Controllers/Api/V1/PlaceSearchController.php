<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Places\PlaceSearchRequest;
use App\Services\Geocoding\Place;
use App\Services\Geocoding\PlaceSearchProvider;
use App\Services\Geocoding\PlaceSearchUnavailableException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;

class PlaceSearchController extends Controller
{
    private const CACHE_SECONDS = 86400;

    public function __invoke(PlaceSearchRequest $request, PlaceSearchProvider $places): JsonResponse
    {
        $query = Str::of($request->string('q')->toString())->squish()->lower()->toString();

        try {
            $results = Cache::remember(
                'place-search:'.md5($query),
                self::CACHE_SECONDS,
                fn (): array => $places->search($query),
            );
        } catch (PlaceSearchUnavailableException $e) {
            Log::warning('Place search failed', ['reason' => $e->getMessage()]);

            return response()->json(
                ['message' => 'Pencarian tempat sedang tidak tersedia. Coba lagi nanti.'],
                Response::HTTP_SERVICE_UNAVAILABLE,
            );
        }

        return response()->json([
            'data' => array_map(fn (Place $p): array => $p->toArray(), $results),
        ]);
    }
}
