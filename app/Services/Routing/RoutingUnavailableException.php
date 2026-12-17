<?php

namespace App\Services\Routing;

use RuntimeException;

/**
 * The routing engine could not produce a route (down, quota, or no path).
 */
class RoutingUnavailableException extends RuntimeException
{
    public static function notConfigured(): self
    {
        return new self('Routing service is not configured.');
    }

    public static function failed(string $reason): self
    {
        return new self("Routing service failed: {$reason}");
    }
}
