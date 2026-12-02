<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', fn (Blueprint $table) => $table->index('display_name', 'users_display_name_index'));
        Schema::table('products', fn (Blueprint $table) => $table->index('name', 'products_name_index'));
    }

    public function down(): void
    {
        Schema::table('users', fn (Blueprint $table) => $table->dropIndex('users_display_name_index'));
        Schema::table('products', fn (Blueprint $table) => $table->dropIndex('products_name_index'));
    }
};
