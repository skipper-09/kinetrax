<?php

namespace App\Services\Geocoding;

final readonly class Place
{
    public function __construct(
        public string $name,
        public string $address,
        public float $lat,
        public float $lng,
        public string $type,
    ) {}

    /**
     * @return array<string, mixed>
     */
    public function toArray(): array
    {
        return [
            'name' => $this->name,
            'address' => $this->address,
            'lat' => $this->lat,
            'lng' => $this->lng,
            'type' => $this->type,
        ];
    }
}
