<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\Request;
use Inertia\Inertia;
use Inertia\Response;

class UserController extends Controller
{
    /**
     * List users with optional search and status filters.
     */
    public function index(Request $request): Response
    {
        $validated = $request->validate([
            'search' => ['nullable', 'string', 'max:255'],
            'status' => ['nullable', 'in:active,deactivated'],
        ]);

        $search = $validated['search'] ?? null;
        $status = $validated['status'] ?? null;

        $users = User::query()
            ->when($search, fn ($query, string $term) => $query->where(
                fn ($query) => $query
                    ->where('name', 'like', "%{$term}%")
                    ->orWhere('email', 'like', "%{$term}%"),
            ))
            ->when($status === 'active', fn ($query) => $query->whereNull('deactivated_at'))
            ->when($status === 'deactivated', fn ($query) => $query->whereNotNull('deactivated_at'))
            ->withCount('tokens')
            ->latest()
            ->paginate(15)
            ->withQueryString()
            ->through(fn (User $user): array => [
                'id' => $user->id,
                'name' => $user->name,
                'email' => $user->email,
                'is_admin' => $user->is_admin,
                'is_active' => $user->isActive(),
                'deactivated_at' => $user->deactivated_at?->toIso8601ZuluString(),
                'tokens_count' => $user->tokens_count,
                'created_at' => $user->created_at?->toIso8601ZuluString(),
            ]);

        return Inertia::render('admin/users/Index', [
            'users' => $users,
            'filters' => [
                'search' => $search ?? '',
                'status' => $status ?? '',
            ],
        ]);
    }
}
