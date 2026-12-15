<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;
use Inertia\Inertia;

class UserDeactivationController extends Controller
{
    /**
     * Deactivate a user account and revoke its API tokens.
     */
    public function store(Request $request, User $user): RedirectResponse
    {
        if ($request->user()?->is($user)) {
            throw ValidationException::withMessages([
                'user' => __('Kamu tidak dapat menonaktifkan akunmu sendiri.'),
            ]);
        }

        $user->deactivate();

        Inertia::flash('toast', __(':name telah dinonaktifkan.', ['name' => $user->name]));

        return back();
    }

    /**
     * Reactivate a previously deactivated account.
     */
    public function destroy(User $user): RedirectResponse
    {
        $user->reactivate();

        Inertia::flash('toast', __(':name telah diaktifkan kembali.', ['name' => $user->name]));

        return back();
    }
}
