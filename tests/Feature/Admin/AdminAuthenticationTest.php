<?php

use App\Models\User;
use Illuminate\Support\Facades\RateLimiter;
use Inertia\Testing\AssertableInertia as Assert;

beforeEach(function () {
    RateLimiter::clear('admin-login');
});

it('shows the admin login page to guests', function () {
    $this->get(route('admin.login'))
        ->assertOk()
        ->assertInertia(fn (Assert $page) => $page->component('admin/auth/Login'));
});

it('redirects guests from the dashboard to the admin login', function () {
    $this->get(route('admin.dashboard'))->assertRedirect(route('admin.login'));
});

it('logs an administrator in', function () {
    $admin = User::factory()->admin()->create(['email' => 'admin@example.com']);

    $this->post(route('admin.login.store'), [
        'email' => 'ADMIN@example.com',
        'password' => 'password',
    ])->assertRedirect(route('admin.dashboard'));

    $this->assertAuthenticatedAs($admin);
});

it('refuses non-admin users', function () {
    User::factory()->create(['email' => 'rider@example.com']);

    $this->post(route('admin.login.store'), [
        'email' => 'rider@example.com',
        'password' => 'password',
    ])->assertSessionHasErrors('email');

    $this->assertGuest();
});

it('refuses deactivated administrators', function () {
    User::factory()->admin()->deactivated()->create(['email' => 'admin@example.com']);

    $this->post(route('admin.login.store'), [
        'email' => 'admin@example.com',
        'password' => 'password',
    ])->assertSessionHasErrors('email');

    $this->assertGuest();
});

it('rejects wrong passwords', function () {
    User::factory()->admin()->create(['email' => 'admin@example.com']);

    $this->post(route('admin.login.store'), [
        'email' => 'admin@example.com',
        'password' => 'wrong-password',
    ])->assertSessionHasErrors('email');

    $this->assertGuest();
});

it('forbids non-admin sessions from the panel', function () {
    $this->actingAs(User::factory()->create())
        ->get(route('admin.dashboard'))
        ->assertForbidden();
});

it('shows dashboard statistics to administrators', function () {
    $admin = User::factory()->admin()->create();
    User::factory()->count(2)->create();
    User::factory()->deactivated()->create();

    $this->actingAs($admin)
        ->get(route('admin.dashboard'))
        ->assertOk()
        ->assertInertia(fn (Assert $page) => $page
            ->component('admin/Dashboard')
            ->where('stats.total_users', 4)
            ->where('stats.active_users', 3)
            ->where('stats.deactivated_users', 1)
            ->has('services', 2));
});

it('logs the administrator out', function () {
    $this->actingAs(User::factory()->admin()->create())
        ->post(route('admin.logout'))
        ->assertRedirect(route('admin.login'));

    $this->assertGuest();
});
