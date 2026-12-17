<?php

namespace App\Services\Geocoding;

use RuntimeException;

class PlaceSearchUnavailableException extends RuntimeException
{
    public static function failed(string $reason): self
    {
        return new self("Place search failed: {$reason}");
    }
}
