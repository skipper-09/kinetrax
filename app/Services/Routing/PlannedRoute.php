<?php

namespace App\Services\Routing;

/**
 * A route computed by a routing engine.
 */
final readonly class PlannedRoute
{
    /**
     * @param  list<array{0: float, 1: float}>  $geometry  [latitude, longitude] pairs
     * @param  list<float|null>  $elevations  meters, aligned with $geometry when the engine provided them
     * @param  list<array{0: float, 1: float}>  $profile  [distance from start in meters, elevation in meters]
     */
    public function __construct(
        public array $geometry,
        public float $distanceMeters,
        public int $durationSeconds,
        public ?float $ascentMeters = null,
        public ?float $descentMeters = null,
        public array $elevations = [],
        public array $profile = [],
    ) {}

    /**
     * Copy with elevation figures filled in.
     *
     * @param  list<array{0: float, 1: float}>  $profile
     */
    public function withElevation(float $ascent, float $descent, array $profile): self
    {
        return new self(
            geometry: $this->geometry,
            distanceMeters: $this->distanceMeters,
            durationSeconds: $this->durationSeconds,
            ascentMeters: $ascent,
            descentMeters: $descent,
            elevations: $this->elevations,
            profile: $profile,
        );
    }

    public function hasElevation(): bool
    {
        return $this->ascentMeters !== null && $this->profile !== [];
    }

    /**
     * @return array<string, mixed>
     */
    public function toArray(): array
    {
        return [
            'distance_m' => round($this->distanceMeters, 1),
            'duration_s' => $this->durationSeconds,
            'ascent_m' => $this->ascentMeters === null ? null : round($this->ascentMeters, 1),
            'descent_m' => $this->descentMeters === null ? null : round($this->descentMeters, 1),
            'elevation_profile' => array_map(
                fn (array $p): array => ['d' => round($p[0]), 'e' => round($p[1], 1)],
                $this->profile,
            ),
            'geometry' => array_map(
                fn (array $p): array => ['lat' => $p[0], 'lng' => $p[1]],
                $this->geometry,
            ),
        ];
    }
}
