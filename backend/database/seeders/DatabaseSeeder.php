<?php

namespace Database\Seeders;

use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        $this->call([
            CurrencySeeder::class,
        ]);

        $adminEmail = config('services.super_admin.email', 'ask.gunjmehta@gmail.com');
        $adminPassword = config('services.super_admin.password', 'ChangeMe@12345');

        User::firstOrCreate(
            ['email' => $adminEmail],
            [
                'name' => 'JND Super Admin',
                'password' => Hash::make($adminPassword),
                'is_super_admin' => true,
                'is_active' => true,
                'subscription_plan' => 'super_admin_unlimited',
            ]
        );
    }
}
