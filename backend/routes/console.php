<?php

use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;
use App\Contracts\MediaStorage;
use App\Models\PostMedia;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

Schedule::command('payments:expire')->everyMinute()->withoutOverlapping();
Schedule::call(function (): void {
    $storage = app(MediaStorage::class);
    PostMedia::query()
        ->where('status', 'temporary')
        ->where('created_at', '<', now()->subDay())
        ->whereDoesntHave('products')
        ->chunkById(100, function ($media) use ($storage): void {
            foreach ($media as $item) {
                if ($item->public_id) $storage->delete($item->public_id, $item->type);
                $item->delete();
            }
        });
})->daily()->name('media:prune-temporary')->withoutOverlapping();
