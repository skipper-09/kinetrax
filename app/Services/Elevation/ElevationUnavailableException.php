<?php

namespace App\Services\Elevation;

use RuntimeException;

class ElevationUnavailableException extends RuntimeException
{
    public static function failed(string $reason): self
    {
        return new self("Elevation service failed: {$reason}");
    }
}
