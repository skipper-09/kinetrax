<?php

use App\Models\User;
use Illuminate\Support\Facades\RateLimiter;

beforeEach(function () {
    RateLimiter::clear('login');
});

it('registers a user and returns a token', function () {
    $response = $this->postJson(route('api.v1.auth.register'), [
        'name' => 'Rider One',
        'email' => 'Rider@Example.com',
        'password' => 'secret-password',
        'password_confirmation' => 'secret-password',
        'device_name' => 'Pixel 8',
    ]);

    $response->assertCreated()
        ->assertJsonStructure(['token', 'token_type', 'user' => ['id', 'name', 'email', 'avatar_url', 'bio', 'measurement_unit', 'created_at']])
        ->assertJsonPath('user.email', 'rider@example.com')
        ->assertJsonPath('user.measurement_unit', 'km');

    $user = User::firstWhere('email', 'rider@example.com');
    expect($user)->not->toBeNull()
        ->and($user->tokens()->first()->name)->toBe('Pixel 8');
});

it('rejects registration with a duplicate email', function () {
    User::factory()->create(['email' => 'taken@example.com']);

    $this->postJson(route('api.v1.auth.register'), [
        'name' => 'Rider',
        'email' => 'TAKEN@example.com',
        'password' => 'secret-password',
        'password_confirmation' => 'secret-password',
        'device_name' => 'Pixel 8',
    ])->assertUnprocessable()->assertJsonValidationErrors('email');
});

it('logs in with valid credentials', function () {
    $user = User::factory()->create(['email' => 'rider@example.com']);

    $this->postJson(route('api.v1.auth.login'), [
        'email' => 'RIDER@example.com',
        'password' => 'password',
        'device_name' => 'Pixel 8',
    ])->assertOk()
        ->assertJsonPath('user.id', $user->id)
        ->assertJsonPath('token_type', 'Bearer');
});

it('rejects invalid credentials', function () {
    User::factory()->create(['email' => 'rider@example.com']);

    $this->postJson(route('api.v1.auth.login'), [
        'email' => 'rider@example.com',
        'password' => 'wrong-password',
        'device_name' => 'Pixel 8',
    ])->assertUnprocessable()->assertJsonValidationErrors('email');
});

it('throttles repeated login attempts', function () {
    $payload = ['email' => 'rider@example.com', 'password' => 'wrong', 'device_name' => 'Pixel 8'];

    foreach (range(1, 5) as $attempt) {
        $this->postJson(route('api.v1.auth.login'), $payload)->assertUnprocessable();
    }

    $this->postJson(route('api.v1.auth.login'), $payload)->assertTooManyRequests();
});

it('returns the authenticated user', function () {
    $user = User::factory()->create();
    $token = $user->createToken('Pixel 8')->plainTextToken;

    $this->withToken($token)
        ->getJson(route('api.v1.me'))
        ->assertOk()
        ->assertJsonPath('data.id', $user->id)
        ->assertJsonMissingPath('data.password');
});

it('requires a token to read the profile', function () {
    $this->getJson(route('api.v1.me'))
        ->assertUnauthorized()
        ->assertJson(['message' => 'Unauthenticated.']);
});

it('revokes the current token on logout', function () {
    $user = User::factory()->create();
    $token = $user->createToken('Pixel 8')->plainTextToken;

    $this->withToken($token)
        ->postJson(route('api.v1.auth.logout'))
        ->assertNoContent();

    expect($user->tokens()->count())->toBe(0);
});
