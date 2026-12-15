<?php

namespace App\Console\Commands;

use App\Models\User;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\Rules\Password;

#[Signature('kinetrax:create-admin {email : Email of the administrator} {--name= : Display name for a new account} {--password= : Password for a new account}')]
#[Description('Create an administrator account, or promote an existing user to administrator')]
class CreateAdminUser extends Command
{
    /**
     * Execute the console command.
     */
    public function handle(): int
    {
        $email = mb_strtolower(trim((string) $this->argument('email')));
        $existingUser = User::firstWhere('email', $email);

        if ($existingUser) {
            $existingUser->forceFill(['is_admin' => true, 'deactivated_at' => null])->save();
            $this->components->info("{$email} sekarang adalah admin.");

            return self::SUCCESS;
        }

        $name = $this->option('name') ?: $this->ask('Nama admin');
        $password = $this->option('password') ?: $this->secret('Password');

        $validator = Validator::make(
            ['email' => $email, 'name' => $name, 'password' => $password],
            [
                'email' => ['required', 'email', 'max:255'],
                'name' => ['required', 'string', 'max:255'],
                'password' => ['required', 'string', Password::defaults()],
            ],
        );

        if ($validator->fails()) {
            foreach ($validator->errors()->all() as $error) {
                $this->components->error($error);
            }

            return self::FAILURE;
        }

        $user = User::create(['name' => $name, 'email' => $email, 'password' => $password]);
        $user->forceFill(['is_admin' => true])->save();

        $this->components->info("Admin {$email} berhasil dibuat.");

        return self::SUCCESS;
    }
}
