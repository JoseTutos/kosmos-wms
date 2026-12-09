<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Módulo 4 · P5–P7: lo confirmado durante el picking. cantidad_despachada se llena solo al finalizar.
 * orden_salida_seriales ya trae "confirmado": no necesita migración.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('orden_salida_detalles', function (Blueprint $table) {
            $table->decimal('cantidad_confirmada', 14, 3)->default(0);
        });

        DB::statement('ALTER TABLE orden_salida_detalles
            ADD CONSTRAINT orden_salida_detalles_confirmada_rango_check CHECK (cantidad_confirmada BETWEEN 0 AND cantidad_solicitada),
            ADD CONSTRAINT orden_salida_detalles_despachada_confirmada_check CHECK (cantidad_despachada <= cantidad_confirmada)');
    }

    public function down(): void
    {
        DB::statement('ALTER TABLE orden_salida_detalles
            DROP CONSTRAINT IF EXISTS orden_salida_detalles_confirmada_rango_check,
            DROP CONSTRAINT IF EXISTS orden_salida_detalles_despachada_confirmada_check');

        Schema::table('orden_salida_detalles', function (Blueprint $table) {
            $table->dropColumn('cantidad_confirmada');
        });
    }
};
