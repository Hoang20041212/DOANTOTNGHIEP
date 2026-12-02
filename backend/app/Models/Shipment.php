<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Shipment extends Model
{
    use HasUlids;
    protected $fillable = ['order_id', 'provider', 'service_code', 'tracking_code', 'shipping_fee', 'status', 'provider_payload', 'estimated_delivery', 'shipped_at', 'delivered_at'];
    protected function casts(): array { return ['shipping_fee' => 'integer', 'provider_payload' => 'array', 'estimated_delivery' => 'datetime', 'shipped_at' => 'datetime', 'delivered_at' => 'datetime']; }
    public function order(): BelongsTo { return $this->belongsTo(Order::class); }
}
