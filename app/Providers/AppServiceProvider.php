<?php

namespace App\Providers;

use App\Models\User;
use App\Services\Elevation\ElevationProvider;
use App\Services\Elevation\OpenMeteoElevationProvider;
use App\Services\Geocoding\NominatimPlaceSearch;
use App\Services\Geocoding\PlaceSearchProvider;
use App\Services\Routing\OpenRouteServiceProvider;
use App\Services\Routing\OsrmRoutingProvider;
use App\Services\Routing\RoutingProvider;
use Carbon\CarbonImmutable;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Date;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use Illuminate\Support\Str;
use Illuminate\Validation\Rules\Password;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        $this->app->bind(PlaceSearchProvider::class, fn (): PlaceSearchProvider => new NominatimPlaceSearch(
            config('services.geocoding.url'),
            config('services.geocoding.country_codes'),
        ));

        $this->app->bind(ElevationProvider::class, fn (): ElevationProvider => new OpenMeteoElevationProvider(
            config('services.elevation.url'),
        ));

        $this->app->bind(RoutingProvider::class, fn (): RoutingProvider => match (config('services.routing.driver')) {
            'openrouteservice' => new OpenRouteServiceProvider(
                config('services.openrouteservice.key'),
                config('services.openrouteservice.base_url'),
            ),
            default => new OsrmRoutingProvider(
                config('services.osrm.bike_url'),
                config('services.osrm.foot_url'),
            ),
        });
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        $this->configureDefaults();
        $this->configureRateLimiting();
        $this->configureAuthorization();
    }

    /**
     * Configure default behaviors for production-ready applications.
     */
    protected function configureDefaults(): void
    {
        Date::use(CarbonImmutable::class);

        DB::prohibitDestructiveCommands(
            app()->isProduction(),
        );

        Password::defaults(fn (): ?Password => app()->isProduction()
            ? Password::min(12)
                ->mixedCase()
                ->letters()
                ->numbers()
                ->symbols()
                ->uncompromised()
            : null,
        );
    }

    /**
     * Configure the rate limiters used by the mobile API.
     */
    protected function configureRateLimiting(): void
    {
        RateLimiter::for('api', fn (Request $request): Limit => Limit::perMinute(120)
            ->by($request->user()?->getAuthIdentifier() ?? $request->ip()));

        RateLimiter::for('login', fn (Request $request): Limit => Limit::perMinute(5)
            ->by(Str::transliterate(Str::lower($request->string('email')->toString()).'|'.$request->ip())));

        RateLimiter::for('admin-login', fn (Request $request): Limit => Limit::perMinute(5)
            ->by(Str::transliterate(Str::lower($request->string('email')->toString()).'|'.$request->ip())));

        // Each request spends provider quota, so keep this much tighter than the default.
        RateLimiter::for('route-planning', fn (Request $request): Limit => Limit::perMinute(10)
            ->by($request->user()?->getAuthIdentifier() ?? $request->ip()));

        // Nominatim allows light use only.
        RateLimiter::for('place-search', fn (Request $request): Limit => Limit::perMinute(20)
            ->by($request->user()?->getAuthIdentifier() ?? $request->ip()));

        RateLimiter::for('register', fn (Request $request): Limit => Limit::perMinute(5)
            ->by($request->ip()));
    }

    /**
     * Register the application's authorization gates.
     */
    protected function configureAuthorization(): void
    {
        Gate::define('access-admin', fn (User $user): bool => $user->canAccessAdminPanel());
    }
}
