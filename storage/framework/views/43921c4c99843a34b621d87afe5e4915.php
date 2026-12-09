<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="utf-8">
    <title>Lista de picking <?php echo e($orden->consecutivo); ?></title>
    <style>
        @page { margin: 24px 28px 34px; }
        body { font-family: "DejaVu Sans", sans-serif; font-size: 9.5px; color: #1e293b; }
        h1 { font-size: 15px; margin: 0; }
        h2 { font-size: 11px; margin: 14px 0 4px; }
        table { width: 100%; border-collapse: collapse; }
        th { background: #e2e8f0; text-align: left; padding: 4px 5px; border: 1px solid #94a3b8; font-size: 8.5px; text-transform: uppercase; }
        td { padding: 5px; border: 1px solid #cbd5e1; vertical-align: top; }
        .num { text-align: right; white-space: nowrap; }
        .mono { font-family: "DejaVu Sans Mono", monospace; }
        .gris { color: #64748b; }
        .check { width: 14px; height: 14px; border: 1px solid #475569; display: inline-block; }
        .advertencia { margin-top: 8px; border: 2px solid #b91c1c; color: #b91c1c; padding: 6px 8px; font-weight: bold; text-align: center; }
        .pie { position: fixed; bottom: -22px; left: 0; right: 0; font-size: 8px; color: #64748b; text-align: center; }
    </style>
</head>
<body>
    <div class="pie">Lista de picking <?php echo e($orden->consecutivo); ?> · impresa <?php echo e($impreso); ?> por <?php echo e($usuario); ?> · NO ES DOCUMENTO DE SALIDA</div>

    <h1>LISTA DE PICKING · <span class="mono"><?php echo e($orden->consecutivo); ?></span></h1>
    <p style="margin: 4px 0 0;">
        <?php echo e($orden->cliente->codigo_corto); ?> · <?php echo e($orden->cliente->razon_social); ?> · Destinatario: <?php echo e($orden->destinatario); ?>

        · Fecha estimada: <?php echo e($orden->fecha_estimada?->format('d/m/Y')); ?> · Estado: <?php echo e($orden->estado->etiqueta()); ?>

        <?php if($orden->operario): ?> · Operario: <?php echo e($orden->operario->nombre); ?> <?php endif; ?>
    </p>

    <div class="advertencia">No es documento de salida. La mercancía sale solo con la Nota de Entrega que emite el sistema al despachar (RS-63, RS-70).</div>

    <?php $__currentLoopData = $tarjetas; $__env->addLoop($__currentLoopData); foreach($__currentLoopData as $tarjeta): $__env->incrementLoopIndices(); $loop = $__env->getLastLoop(); ?>
        <h2>BL <span class="mono"><?php echo e($tarjeta['bl']->numero_bl); ?></span> · <?php echo e($tarjeta['detalles']->count()); ?> líneas</h2>
        <table>
            <thead>
                <tr>
                    <th style="width: 3%;"></th>
                    <th style="width: 8%;">Bodega</th>
                    <th style="width: 10%;">Ubicación</th>
                    <th style="width: 14%;">Pallet</th>
                    <th style="width: 14%;">Bulto</th>
                    <th>Producto</th>
                    <th style="width: 10%;">Tipo</th>
                    <th class="num" style="width: 10%;">Por recoger</th>
                </tr>
            </thead>
            <tbody>
                <?php $__currentLoopData = $tarjeta['detalles']; $__env->addLoop($__currentLoopData); foreach($__currentLoopData as $detalle): $__env->incrementLoopIndices(); $loop = $__env->getLastLoop(); ?>
                    <?php
                        $linea = $detalle->bultoDetalle;
                        $pallet = $linea?->bulto?->pallet;
                    ?>
                    <tr>
                        <td><span class="check"></span></td>
                        <td class="mono"><?php echo e($pallet?->bodega?->codigo ?? '—'); ?></td>
                        <td class="mono"><?php echo e($pallet?->ubicacion?->codigo ?? $pallet?->referencia_ubicacion ?? '—'); ?></td>
                        <td class="mono"><?php echo e($pallet?->codigo ?? '—'); ?></td>
                        <td class="mono"><?php echo e($linea?->bulto?->codigo ?? '—'); ?></td>
                        <td>
                            <span class="mono"><?php echo e($linea?->producto?->sku); ?></span> · <?php echo e($linea?->producto?->descripcion); ?>

                            <?php if($detalle->tipo_linea->value === 'SERIAL'): ?>
                                <br><span class="gris">Seriales:</span>
                                <span class="mono"><?php echo e($detalle->seriales->where('confirmado', false)->map(fn ($s) => $s->serial?->codigo)->filter()->implode(', ')); ?></span>
                            <?php endif; ?>
                        </td>
                        <td><?php echo e($detalle->tipo_linea->etiqueta()); ?></td>
                        <td class="num"><?php echo e($detalle->pendiente); ?> <?php echo e($linea?->producto?->unidad_medida?->value); ?></td>
                    </tr>
                <?php endforeach; $__env->popLoop(); $loop = $__env->getLastLoop(); ?>
            </tbody>
        </table>
    <?php endforeach; $__env->popLoop(); $loop = $__env->getLastLoop(); ?>
</body>
</html>
<?php /**PATH E:\Kosmos\resources\views/pdf/lista-picking.blade.php ENDPATH**/ ?>