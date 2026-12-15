<?php

use App\Models\User;
use Inertia\Testing\AssertableInertia as Assert;

it('lists users with pagination', function () {
    $admin = User::factory()->admin()->create();
    User::factory()->count(20)->create();

    $this->actingAs($admin)
        ->get(route('admin.users.index'))
        ->assertOk()
        ->assertInertia(fn (Assert $page) => $page
            ->component('admin/users/Index')
            ->has('users.data', 15)
            ->where('users.total', 21)
            ->missing('users.data.0.password'));
});

it('filters users by search term', function () {
    $admin = User::factory()->admin()->create(['name' => 'Admin']);
    User::factory()->create(['name' => 'Budi Pesepeda', 'email' => 'budi@example.com']);
    User::factory()->create(['name' => 'Siti', 'email' => 'siti@example.com']);

    $this->actingAs($admin)
        ->get(route('admin.users.index', ['search' => 'budi']))
        ->assertInertia(fn (Assert $page) => $page
            ->has('users.data', 1)
            ->where('users.data.0.email', 'budi@example.com')
            ->where('filters.search', 'budi'));
});

it('filters users by status', function () {
    $admin = User::factory()->admin()->create();
    User::factory()->deactivated()->create(['email' => 'off@example.com']);

    $this->actingAs($admin)
        ->get(route('admin.users.index', ['status' => 'deactivated']))
        ->assertInertia(fn (Assert $page) => $page
            ->has('users.data', 1)
            ->where('users.data.0.email', 'off@example.com'));
});

it('deactivates a user and revokes their api tokens', function () {
    $admin = User::factory()->admin()->create();
    $rider = User::factory()->create();
    $rider->createToken('Pixel 8');

    $this->actingAs($admin)
        ->from(route('admin.users.index'))
        ->post(route('admin.users.deactivation.store', $rider))
        ->assertRedirect(route('admin.users.index'));

    $rider->refresh();
    expect($rider->isActive())->toBeFalse()
        ->and($rider->tokens()->count())->toBe(0);
});

it('prevents a deactivated user from logging in through the api', function () {
    User::factory()->deactivated()->create(['email' => 'rider@example.com']);

    $this->postJson(route('api.v1.auth.login'), [
        'email' => 'rider@example.com',
        'password' => 'password',
        'device_name' => 'Pixel 8',
    ])->assertUnprocessable()->assertJsonValidationErrors('email');
});

it('reactivates a user', function () {
    $admin = User::factory()->admin()->create();
    $rider = User::factory()->deactivated()->create();

    $this->actingAs($admin)
        ->delete(route('admin.users.deactivation.destroy', $rider))
        ->assertRedirect();

    expect($rider->refresh()->isActive())->toBeTrue();
});

it('does not let an administrator deactivate themselves', function () {
    $admin = User::factory()->admin()->create();

    $this->actingAs($admin)
        ->post(route('admin.users.deactivation.store', $admin))
        ->assertSessionHasErrors('user');

    expect($admin->refresh()->isActive())->toBeTrue();
});

it('forbids non-admins from managing users', function () {
    $rider = User::factory()->create();
    $other = User::factory()->create();

    $this->actingAs($rider)
        ->post(route('admin.users.deactivation.store', $other))
        ->assertForbidden();

    expect($other->refresh()->isActive())->toBeTrue();
});
