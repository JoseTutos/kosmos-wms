<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Módulo 4 · §5 de las decisiones: quién crea la orden, quién la recoge (P2, P3),
 * anulación (O11), despacho (P7) y cierre parcial autorizado (P9).
 * usuario_id es obligatorio: la tabla debe estar vacía (si tiene datos de prueba, migrate:fresh --seed).
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('ordenes_salida', function (Blueprint $table) {
            $table->foreignId('usuario_id')->constrained('users');
            $table->foreignId('operario_id')->nullable()->constrained('users');
            $table->timestampTz('tomada_at')->nullable();
            $table->timestampTz('despachado_at')->nullable();
            $table->string('motivo_anulacion', 500)->nullable();
            $table->string('motivo_cierre_parcial', 500)->nullable();
            $table->foreignId('cierre_autorizado_por_id')->nullable()->constrained('users');

            $table->index(['estado', 'operario_id'], 'os_estado_operario_idx');
        });

        DB::statement("ALTER TABLE ordenes_salida
            ADD CONSTRAINT ordenes_salida_operario_check CHECK (estado <> 'EN_PICKING' OR operario_id IS NOT NULL),
            ADD CONSTRAINT ordenes_salida_anulacion_check CHECK (estado <> 'ANULADA' OR motivo_anulacion IS NOT NULL),
            ADD CONSTRAINT ordenes_salida_despacho_check CHECK (estado NOT IN ('DESPACHADO','DESPACHADO_PARCIAL') OR despachado_at IS NOT NULL),
            ADD CONSTRAINT ordenes_salida_cierre_parcial_check CHECK (estado <> 'DESPACHADO_PARCIAL' OR (motivo_cierre_parcial IS NOT NULL AND cierre_autorizado_por_id IS NOT NULL))");
    }

    public function down(): void
    {
        DB::statement('ALTER TABLE ordenes_salida
            DROP CONSTRAINT IF EXISTS ordenes_salida_operario_check,
            DROP CONSTRAINT IF EXISTS ordenes_salida_anulacion_check,
            DROP CONSTRAINT IF EXISTS ordenes_salida_despacho_check,
            DROP CONSTRAINT IF EXISTS ordenes_salida_cierre_parcial_check');

        Schema::table('ordenes_salida', function (Blueprint $table) {
            $table->dropIndex('os_estado_operario_idx');
            $table->dropConstrainedForeignId('cierre_autorizado_por_id');
            $table->dropConstrainedForeignId('operario_id');
            $table->dropConstrainedForeignId('usuario_id');
            $table->dropColumn(['tomada_at', 'despachado_at', 'motivo_anulacion', 'motivo_cierre_parcial']);
        });
    }
};
