<?php

namespace App\Http\Requests\Api\V1\Routes;

use App\Enums\SportType;
use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class RouteSuggestionRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /**
     * Either `distance_km` (round trip from start) or `end` (point to point).
     *
     * @return array<string, ValidationRule|array<mixed>|string>
     */
    public function rules(): array
    {
        return [
            'sport' => ['required', Rule::enum(SportType::class)],
            'start' => ['required', 'array:lat,lng'],
            'start.lat' => ['required', 'numeric', 'between:-90,90'],
            'start.lng' => ['required', 'numeric', 'between:-180,180'],
            'end' => ['nullable', 'array:lat,lng'],
            'end.lat' => ['required_with:end', 'numeric', 'between:-90,90'],
            'end.lng' => ['required_with:end', 'numeric', 'between:-180,180'],
            // The routing engine caps round trips at 100 km.
            'distance_km' => ['required_without:end', 'nullable', 'numeric', 'min:1', 'max:100'],
        ];
    }
}
