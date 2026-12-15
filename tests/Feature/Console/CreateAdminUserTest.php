<?php

use App\Models\User;

it('creates a new administrator', function () {
    $this->artisan('kinetrax:create-admin', [
        'email' => 'Admin@Example.com',
        '--name' => 'Admin',
        '--password' => 'secret-password',
    ])->assertSuccessful();

    $admin = User::firstWhere('email', 'admin@example.com');
    expect($admin)->not->toBeNull()
        ->and($admin->is_admin)->toBeTrue();
});

it('promotes an existing user', function () {
    $user = User::factory()->deactivated()->create(['email' => 'rider@example.com']);

    $this->artisan('kinetrax:create-admin', ['email' => 'rider@example.com'])
        ->assertSuccessful();

    $user->refresh();
    expect($user->is_admin)->toBeTrue()
        ->and($user->isActive())->toBeTrue();
});

it('fails on invalid input', function () {
    $this->artisan('kinetrax:create-admin', [
        'email' => 'not-an-email',
        '--name' => 'Admin',
        '--password' => 'secret-password',
    ])->assertFailed();

    expect(User::count())->toBe(0);
});
