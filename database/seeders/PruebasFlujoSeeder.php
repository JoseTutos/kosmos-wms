<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Carbon\Carbon;

class PruebasFlujoSeeder extends Seeder
{
    public function run(): void
    {
        $now = Carbon::now();
        $fechaHoy = $now->format('dmy'); // Formato DDMMAA para códigos (ej: 271126)

        // ==========================================
        // 1. USUARIOS (Idempotente)
        // ==========================================
        DB::table('users')->updateOrInsert(
            ['email' => 'operario@kosmos.com'],
            ['nombre' => 'Operario Prueba', 'password' => Hash::make('password123'), 'rol' => 'OPERARIO', 'estado' => 'ACTIVO', 'created_at' => $now, 'updated_at' => $now]
        );
        DB::table('users')->updateOrInsert(
            ['email' => 'supervisor@kosmos.com'],
            ['nombre' => 'Supervisor Prueba', 'password' => Hash::make('password123'), 'rol' => 'SUPERVISOR', 'estado' => 'ACTIVO', 'created_at' => $now, 'updated_at' => $now]
        );

        $operarioId = DB::table('users')->where('email', 'operario@kosmos.com')->value('id');
        $supervisorId = DB::table('users')->where('email', 'supervisor@kosmos.com')->value('id');

        // ==========================================
        // 2. CLIENTES (Idempotente)
        // ==========================================
        $clientes = [
            ['nit' => '900123456-7', 'codigo_corto' => 'ACME', 'razon_social' => 'IMPORTADORA ACME S.A.S.', 'direccion' => 'Calle 123, Bogotá', 'telefono' => '6015551234', 'contacto_nombre' => 'Juan Pérez', 'estado' => 'ACTIVO'],
            ['nit' => '900765432-1', 'codigo_corto' => 'DELVAL', 'razon_social' => 'DISTRIBUIDORA DEL VALLE S.A.S.', 'direccion' => 'Carrera 50, Cali', 'telefono' => '6025559876', 'contacto_nombre' => 'María González', 'estado' => 'ACTIVO'],
            ['nit' => '900555777-3', 'codigo_corto' => 'TECAND', 'razon_social' => 'TECNOLOGÍA ANDINA S.A.S.', 'direccion' => 'Avenida 68, Medellín', 'telefono' => '6045554321', 'contacto_nombre' => 'Carlos Rodríguez', 'estado' => 'ACTIVO'],
        ];

        foreach ($clientes as $cliente) {
            DB::table('clientes')->updateOrInsert(
                ['codigo_corto' => $cliente['codigo_corto']],
                array_merge($cliente, ['created_at' => $now, 'updated_at' => $now])
            );
        }
        
        $acmeId = DB::table('clientes')->where('codigo_corto', 'ACME')->value('id');
        $delvalId = DB::table('clientes')->where('codigo_corto', 'DELVAL')->value('id');

        // ==========================================
        // 3. PRODUCTOS (Idempotente)
        // ==========================================
        $productos = [
            ['cliente_id' => $acmeId, 'sku' => 'ACME-00001', 'descripcion' => 'Laptop HP ProBook', 'tipo_almacenamiento' => 'PALETIZADO', 'unidad_medida' => 'UND', 'peso_unitario_kg' => 1.800, 'stock_minimo' => 20.000, 'estado' => 'ACTIVO'],
            ['cliente_id' => $acmeId, 'sku' => 'ACME-00002', 'descripcion' => 'Monitor Dell 24"', 'tipo_almacenamiento' => 'PALETIZADO', 'unidad_medida' => 'UND', 'peso_unitario_kg' => 5.200, 'stock_minimo' => 15.000, 'estado' => 'ACTIVO'],
            ['cliente_id' => $delvalId, 'sku' => 'DELVAL-00001', 'descripcion' => 'Tela Algodón Premium', 'tipo_almacenamiento' => 'GRANEL', 'unidad_medida' => 'KG', 'peso_unitario_kg' => 25.000, 'stock_minimo' => 100.000, 'estado' => 'ACTIVO'],
            ['cliente_id' => $delvalId, 'sku' => 'DELVAL-00002', 'descripcion' => 'Tinte Textil Azul', 'tipo_almacenamiento' => 'GRANEL', 'unidad_medida' => 'LT', 'peso_unitario_kg' => 1.100, 'stock_minimo' => 50.000, 'estado' => 'ACTIVO'],
        ];

        foreach ($productos as $producto) {
            DB::table('productos')->updateOrInsert(
                ['sku' => $producto['sku']],
                array_merge($producto, ['created_at' => $now, 'updated_at' => $now])
            );
        }
        
        $acmeProd1 = DB::table('productos')->where('sku', 'ACME-00001')->value('id');
        $acmeProd2 = DB::table('productos')->where('sku', 'ACME-00002')->value('id');
        $delvalProd1 = DB::table('productos')->where('sku', 'DELVAL-00001')->value('id');

        // ==========================================
        // 4. BODEGAS Y UBICACIONES (Idempotente)
        // ==========================================
        $bodegas = [
            ['codigo' => 'BOD-A', 'nombre' => 'Bodega Principal', 'tamano_m2' => 500.00, 'maneja_ubicaciones' => true, 'estado' => 'ACTIVA', 'm2_ocupados' => 0.00],
            ['codigo' => 'BOD-B', 'nombre' => 'Bodega Secundaria', 'tamano_m2' => 300.00, 'maneja_ubicaciones' => false, 'estado' => 'ACTIVA', 'm2_ocupados' => 0.00],
        ];

        foreach ($bodegas as $bodega) {
            DB::table('bodegas')->updateOrInsert(
                ['codigo' => $bodega['codigo']],
                array_merge($bodega, ['created_at' => $now, 'updated_at' => $now])
            );
        }

        $bodAId = DB::table('bodegas')->where('codigo', 'BOD-A')->value('id');
        $bodBId = DB::table('bodegas')->where('codigo', 'BOD-B')->value('id');

        $ubicaciones = [
            ['bodega_id' => $bodAId, 'codigo' => 'A-01', 'estado' => 'ACTIVA'],
            ['bodega_id' => $bodAId, 'codigo' => 'A-02', 'estado' => 'ACTIVA'],
        ];

        foreach ($ubicaciones as $ubicacion) {
            DB::table('ubicaciones')->updateOrInsert(
                ['bodega_id' => $ubicacion['bodega_id'], 'codigo' => $ubicacion['codigo']],
                array_merge($ubicacion, ['created_at' => $now, 'updated_at' => $now])
            );
        }
        $ubicacionA1 = DB::table('ubicaciones')->where('codigo', 'A-01')->where('bodega_id', $bodAId)->value('id');

        // =========================================================================
        // ESCENARIO A: MÓDULO 2 (Recepción desde cero - BL PROGRAMADO)
        // =========================================================================
        DB::table('bls')->updateOrInsert(
            ['numero_bl' => 'BL-2026-TEST-001'],
            [
                'cliente_id' => $acmeId,
                'fecha_ingreso' => $now->toDateString(),
                'factura_comercial' => 'FAC-ACME-999',
                'estado' => 'PROGRAMADO', 
                'created_at' => $now, 'updated_at' => $now,
            ]
        );
        $bl1Id = DB::table('bls')->where('numero_bl', 'BL-2026-TEST-001')->value('id');

        if (!DB::table('bl_detalles')->where('bl_id', $bl1Id)->exists()) {
            DB::table('bl_detalles')->insert([
                ['bl_id' => $bl1Id, 'producto_id' => $acmeProd1, 'bultos_esperados' => 10, 'unidades_esperadas' => 100.000, 'peso_bruto_kg' => 180.000, 'created_at' => $now, 'updated_at' => $now],
                ['bl_id' => $bl1Id, 'producto_id' => $acmeProd2, 'bultos_esperados' => 5, 'unidades_esperadas' => 50.000, 'peso_bruto_kg' => 260.000, 'created_at' => $now, 'updated_at' => $now],
            ]);
        }

        // =========================================================================
        // ESCENARIO B: MÓDULO 4 (Picking listo: Ya recibido, ubicado y legalizado)
        // =========================================================================
        DB::table('bls')->updateOrInsert(
            ['numero_bl' => 'BL-2026-TEST-002'],
            [
                'cliente_id' => $delvalId,
                'fecha_ingreso' => $now->subDays(5)->toDateString(),
                'factura_comercial' => 'FAC-DELVAL-888',
                'estado' => 'RECIBIDO',
                'created_at' => $now, 'updated_at' => $now,
            ]
        );
        $bl2Id = DB::table('bls')->where('numero_bl', 'BL-2026-TEST-002')->value('id');

        if (!DB::table('bl_detalles')->where('bl_id', $bl2Id)->exists()) {
            DB::table('bl_detalles')->insert([
                ['bl_id' => $bl2Id, 'producto_id' => $delvalProd1, 'bultos_esperados' => 5, 'unidades_esperadas' => 500.000, 'peso_bruto_kg' => 500.000, 'created_at' => $now, 'updated_at' => $now],
            ]);
        }

        // Verificar si ya creamos el pallet para este BL (para no duplicar)
        $pallet = DB::table('pallets')->where('bl_id', $bl2Id)->first();
        if (!$pallet) {
            $palletId = DB::table('pallets')->insertGetId([
                'codigo' => 'PLT-' . $fechaHoy . '-0001',
                'bl_id' => $bl2Id,
                'bodega_id' => $bodAId,
                'ubicacion_id' => $ubicacionA1,
                'estado' => 'UBICADO',
                'created_at' => $now, 'updated_at' => $now,
            ]);

            $bultoId = DB::table('bultos')->insertGetId([
                'codigo' => 'BUL-' . $fechaHoy . '-0001',
                'bl_id' => $bl2Id,
                'pallet_id' => $palletId,
                'bodega_id' => null, // Restricción CHECK: pallet_id IS NULL OR bodega_id IS NULL
                'peso_bruto_kg' => 500.000,
                'estado' => 'UBICADO',
                'created_at' => $now, 'updated_at' => $now,
            ]);

            $bultoDetalleId = DB::table('bulto_detalles')->insertGetId([
                'bulto_id' => $bultoId,
                'bl_id' => $bl2Id,
                'producto_id' => $delvalProd1,
                'cantidad_recibida' => 500.000,
                'cantidad_legalizada' => 500.000, // 100% legalizado, listo para salir
                'cantidad_reservada' => 0.000,
                'cantidad_despachada' => 0.000,
                'serializado' => false,
                'created_at' => $now, 'updated_at' => $now,
            ]);

            DB::table('existencias')->updateOrInsert(
                ['cliente_id' => $delvalId, 'producto_id' => $delvalProd1, 'bodega_id' => $bodAId, 'bl_id' => $bl2Id],
                [
                    'cantidad_cuarentena' => 0.000,
                    'cantidad_legalizada' => 500.000,
                    'cantidad_reservada' => 0.000,
                    'created_at' => $now, 'updated_at' => $now,
                ]
            );

            if (!DB::table('movimientos')->where('documento_ref', 'BL-2026-TEST-002')->where('tipo', 'RECEPCION')->exists()) {
                DB::table('movimientos')->insert([
                    ['tipo' => 'RECEPCION', 'bulto_detalle_id' => $bultoDetalleId, 'bodega_id' => $bodAId, 'estado_legal' => 'CUARENTENA', 'cantidad' => 500.000, 'documento_ref' => 'BL-2026-TEST-002', 'usuario_id' => $operarioId, 'created_at' => $now->subDays(5)],
                    ['tipo' => 'TRASLADO', 'bulto_detalle_id' => $bultoDetalleId, 'bodega_id' => $bodAId, 'estado_legal' => 'CUARENTENA', 'cantidad' => 500.000, 'documento_ref' => 'PLT-' . $fechaHoy . '-0001', 'usuario_id' => $operarioId, 'created_at' => $now->subDays(4)],
                    ['tipo' => 'LEGALIZACION', 'bulto_detalle_id' => $bultoDetalleId, 'bodega_id' => $bodAId, 'estado_legal' => 'LEGALIZADA', 'cantidad' => 500.000, 'documento_ref' => 'LEG-2026-00001', 'usuario_id' => $supervisorId, 'created_at' => $now->subDays(3)],
                ]);
            }
        }

        $this->command->info('✅ Seeder ejecutado con éxito (100% Query Builder, sin errores de Eloquent).');
        $this->command->info('📦 Escenario A (Módulo 2): BL-2026-TEST-001 (PROGRAMADO) listo para recibir.');
        $this->command->info('📦 Escenario B (Módulo 4): BL-2026-TEST-002 (RECIBIDO, UBICADO, LEGALIZADO) listo para Orden de Salida.');
        $this->command->info('👤 Usuarios: operario@kosmos.com / supervisor@kosmos.com (pass: password123)');
    }
}