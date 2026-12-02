<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Address extends Model
{
    use HasUlids;

    protected $fillable = ['user_id', 'receiver_name', 'phone', 'province', 'district', 'ward', 'address_line', 'is_default', 'provider_mappings'];

    protected function casts(): array
    {
        return ['is_default' => 'boolean', 'provider_mappings' => 'array'];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
