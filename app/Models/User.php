<?php

namespace App\Models;

// use Illuminate\Contracts\Auth\MustVerifyEmail;
use App\Enums\MeasurementUnit;
use Database\Factories\UserFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Illuminate\Support\Carbon;
use Laravel\Sanctum\HasApiTokens;

/**
 * @property int $id
 * @property string $name
 * @property string $email
 * @property Carbon|null $email_verified_at
 * @property string $password
 * @property string|null $avatar_path
 * @property string|null $bio
 * @property MeasurementUnit $measurement_unit
 * @property bool $is_admin
 * @property Carbon|null $deactivated_at
 * @property string|null $remember_token
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 */
#[Fillable(['name', 'email', 'password', 'bio', 'measurement_unit'])]
#[Hidden(['password', 'remember_token'])]
class User extends Authenticatable
{
    /** @use HasFactory<UserFactory> */
    use HasApiTokens, HasFactory, Notifiable;

    /**
     * The model's default attribute values.
     *
     * @var array<string, mixed>
     */
    protected $attributes = [
        'measurement_unit' => 'km',
        'is_admin' => false,
    ];

    /**
     * Get the attributes that should be cast.
     *
     * @return array<string, string|class-string>
     */
    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
            'measurement_unit' => MeasurementUnit::class,
            'is_admin' => 'boolean',
            'deactivated_at' => 'datetime',
        ];
    }

    /**
     * Determine whether the account is allowed to sign in.
     */
    public function isActive(): bool
    {
        return $this->deactivated_at === null;
    }

    /**
     * Determine whether the user may use the admin panel.
     */
    public function canAccessAdminPanel(): bool
    {
        return $this->is_admin && $this->isActive();
    }

    /**
     * Deactivate the account and revoke every API token it holds.
     */
    public function deactivate(): void
    {
        $this->forceFill(['deactivated_at' => now()])->save();
        $this->tokens()->delete();
    }

    /**
     * Restore a previously deactivated account.
     */
    public function reactivate(): void
    {
        $this->forceFill(['deactivated_at' => null])->save();
    }
}
