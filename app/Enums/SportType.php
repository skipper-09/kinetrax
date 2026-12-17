<?php

namespace App\Enums;

enum SportType: string
{
    case Cycling = 'cycling';
    case Running = 'running';
    case Walking = 'walking';
    case Hiking = 'hiking';

    /**
     * Routing profile name understood by OpenRouteService.
     */
    public function openRouteServiceProfile(string $variant = 'regular'): string
    {
        return match ($this) {
            self::Cycling => match ($variant) {
                'road' => 'cycling-road',
                'mountain' => 'cycling-mountain',
                default => 'cycling-regular',
            },
            self::Running, self::Walking => 'foot-walking',
            self::Hiking => 'foot-hiking',
        };
    }
}
