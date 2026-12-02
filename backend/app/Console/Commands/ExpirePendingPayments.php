<?php

namespace App\Console\Commands;

use App\Services\PaymentService;
use Illuminate\Console\Command;

class ExpirePendingPayments extends Command
{
    protected $signature = 'payments:expire';

    protected $description = 'Expire online payments, cancel their orders, and restore reserved stock';

    public function handle(PaymentService $payments): int
    {
        $this->info($payments->expirePending().' payment(s) expired.');

        return self::SUCCESS;
    }
}
