<?php

namespace App\Support;

use Illuminate\Support\Facades\Log;
use Throwable;

trait BroadcastsSafely
{
    private function broadcastSafely(object $event): void
    {
        try {
            $pending = broadcast($event);
            $pending->toOthers();
            unset($pending);
            if (config('app.debug')) {
                Log::debug('Realtime event dispatched', ['event' => $event::class]);
            }
        } catch (Throwable $exception) {
            Log::warning('Realtime event dispatch failed', [
                'event' => $event::class,
                'exception' => $exception::class,
            ]);
            report($exception);
        }
    }
}
