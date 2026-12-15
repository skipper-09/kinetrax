<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\User;
use Inertia\Inertia;
use Inertia\Response;
use Laravel\Sanctum\PersonalAccessToken;

class DashboardController extends Controller
{
    /**
     * Show the admin overview.
     */
    public function __invoke(): Response
    {
        return Inertia::render('admin/Dashboard', [
            'stats' => [
                'total_users' => User::count(),
                'active_users' => User::whereNull('deactivated_at')->count(),
                'deactivated_users' => User::whereNotNull('deactivated_at')->count(),
                'new_users_this_week' => User::where('created_at', '>=', now()->startOfWeek())->count(),
                'active_tokens' => PersonalAccessToken::count(),
            ],
            'services' => [
                [
                    'name' => 'Routing (GraphHopper)',
                    'status' => 'not_configured',
                    'note' => 'Dikonfigurasi di Fase D.',
                ],
                [
                    'name' => 'Sinkronisasi aktivitas',
                    'status' => 'not_configured',
                    'note' => 'Dikonfigurasi di Fase G.',
                ],
            ],
        ]);
    }
}
