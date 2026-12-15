<?php

it('renders unknown api routes as json', function () {
    $this->get('/api/v1/does-not-exist')
        ->assertNotFound()
        ->assertHeader('Content-Type', 'application/json')
        ->assertJsonStructure(['message']);
});

it('renders validation errors with message and errors keys', function () {
    $this->post('/api/v1/auth/login', [])
        ->assertUnprocessable()
        ->assertJsonStructure(['message', 'errors' => ['email', 'password', 'device_name']]);
});
