<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="utf-8">
    <title><?php echo e($nota); ?></title>
    <style>
        @page { margin: 26px 30px 40px; }
        body { font-family: "DejaVu Sans", sans-serif; font-size: 9.5px; color: #1e293b; }
        h1 { font-size: 16px; margin: 0; }
        h2 { font-size: 11px; margin: 14px 0 4px; }
        table { width: 100%; border-collapse: collapse; }
        .encabezado td { vertical-align: top; padding: 0; }
        .marco { border: 1px solid #94a3b8; padding: 6px 8px; }
        .datos td { padding: 3px 6px; border: 1px solid #cbd5e1; }
        .datos .etiqueta { width: 16%; background: #f1f5f9; font-weight: bold; }
        .lineas th { background: #e2e8f0; text-align: left; padding: 4px 5px; border: 1px solid #94a3b8; font-size: 8.5px; text-transform: uppercase; }
        .lineas td { padding: 4px 5px; border: 1px solid #cbd5e1; vertical-align: top; }
        .num { text-align: right; white-space: nowrap; }
        .mono { font-family: "DejaVu Sans Mono", monospace; }
        .gris { color: #64748b; }
        .falto { color: #9a3412; font-weight: bold; }
        .subtotal td { background: #f8fafc; font-weight: bold; }
        .aviso { margin-top: 8px; border: 1px solid #f59e0b; background: #fffbeb; padding: 6px 8px; }
        .firmas td { width: 50%; vertical-align: top; padding: 0 10px 0 0; }
        .renglon { border-bottom: 1px solid #475569; height: 20px; }
        .pie { position: fixed; bottom: -26px; left: 0; right: 0; font-size: 8px; color: #64748b; text-align: center; }
    </style>
</head>
<body>
    <div class="pie"><?php echo e($nota); ?> · Documento generado por Kosmos WMS al momento del despacho. Es inmutable: toda reimpresión entrega este mismo archivo.</div>

    <table class="encabezado">
        <tr>
            <td style="width: 60%;">
                <h1>NOTA DE ENTREGA</h1>
                <p style="margin: 4px 0 0;"><strong><?php echo e($operador['nombre']); ?></strong><?php if($operador['nit']): ?> · NIT <?php echo e($operador['nit']); ?><?php endif; ?></p>
                <p class="gris" style="margin: 2px 0 0;">Operador logístico · Zona Franca</p>
            </td>
            <td style="width: 40%;">
                <div class="marco">
                    <p style="margin: 0;"><strong>N.º</strong> <span class="mono"><?php echo e($nota); ?></span></p>
                    <p style="margin: 2px 0 0;"><strong>Orden de salida</strong> <span class="mono"><?php echo e($orden->consecutivo); ?></span></p>
                    <p style="margin: 2px 0 0;"><strong>Fecha del despacho</strong> <?php echo e($fecha); ?></p>
                    <p style="margin: 2px 0 0;"><strong>Estado</strong> <?php echo e($orden->estado->etiqueta()); ?></p>
                </div>
            </td>
        </tr>
    </table>

    <table class="datos" style="margin-top: 10px;">
        <tr>
            <td class="etiqueta">Cliente</td>
            <td><?php echo e($orden->cliente->razon_social); ?> · NIT <?php echo e($orden->cliente->nit); ?></td>
            <td class="etiqueta">Destinatario</td>
            <td><?php echo e($orden->destinatario); ?></td>
        </tr>
    </table>

    <?php if($parcial): ?>
        <div class="aviso">
            <strong>Cierre parcial</strong> autorizado por <?php echo e($autorizo ?? '—'); ?>. Motivo: <?php echo e($orden->motivo_cierre_parcial); ?>.
            Se muestra lo solicitado frente a lo despachado; lo no despachado volvió a quedar disponible en bodega.
        </div>
    <?php endif; ?>

    <?php $__currentLoopData = $bls; $__env->addLoop($__currentLoopData); foreach($__currentLoopData as $bl): $__env->incrementLoopIndices(); $loop = $__env->getLastLoop(); ?>
        <h2>BL <span class="mono"><?php echo e($bl['numero_bl']); ?></span></h2>
        <table class="lineas">
            <thead>
                <tr>
                    <th style="width: 16%;">Bulto</th>
                    <th style="width: 14%;">Pallet</th>
                    <th>Producto</th>
                    <th style="width: 10%;">Tipo</th>
                    <?php if($parcial): ?>
                        <th class="num" style="width: 10%;">Solicitado</th>
                    <?php endif; ?>
                    <th class="num" style="width: 10%;">Despachado</th>
                    <th style="width: 5%;">Und.</th>
                </tr>
            </thead>
            <tbody>
                <?php $__currentLoopData = $bl['lineas']; $__env->addLoop($__currentLoopData); foreach($__currentLoopData as $linea): $__env->incrementLoopIndices(); $loop = $__env->getLastLoop(); ?>
                    <tr>
                        <td class="mono"><?php echo e($linea['bulto']); ?></td>
                        <td class="mono"><?php echo e($linea['pallet']); ?></td>
                        <td>
                            <span class="mono"><?php echo e($linea['sku']); ?></span> · <?php echo e($linea['descripcion']); ?>

                            <?php if($linea['seriales'] !== []): ?>
                                <br><span class="gris">Seriales (<?php echo e(count($linea['seriales'])); ?>):</span> <span class="mono"><?php echo e(implode(', ', $linea['seriales'])); ?></span>
                            <?php endif; ?>
                        </td>
                        <td><?php echo e($linea['tipo']); ?></td>
                        <?php if($parcial): ?>
                            <td class="num"><?php echo e($linea['solicitado']); ?></td>
                        <?php endif; ?>
                        <td class="<?php echo \Illuminate\Support\Arr::toCssClasses(['num', 'falto' => $parcial && $linea['falto']]); ?>"><?php echo e($linea['despachado']); ?></td>
                        <td><?php echo e($linea['unidad']); ?></td>
                    </tr>
                <?php endforeach; $__env->popLoop(); $loop = $__env->getLastLoop(); ?>
                <tr class="subtotal">
                    <td colspan="4">Subtotal BL <?php echo e($bl['numero_bl']); ?></td>
                    <?php if($parcial): ?>
                        <td class="num"><?php echo e($bl['solicitado']); ?></td>
                    <?php endif; ?>
                    <td class="num" colspan="2"><?php echo e($bl['despachado']); ?></td>
                </tr>
            </tbody>
        </table>
    <?php endforeach; $__env->popLoop(); $loop = $__env->getLastLoop(); ?>

    <table class="datos" style="margin-top: 12px;">
        <tr>
            <td class="etiqueta">Total despachado</td>
            <td><strong><?php echo e($despachado); ?></strong><?php if($seriales > 0): ?> · <?php echo e($seriales); ?> seriales <?php endif; ?></td>
            <?php if($parcial): ?>
                <td class="etiqueta">Total solicitado</td>
                <td><?php echo e($solicitado); ?></td>
            <?php endif; ?>
        </tr>
    </table>

    <table class="firmas" style="margin-top: 26px;">
        <tr>
            <td>
                <h2 style="margin-top: 0;">Entrega</h2>
                <p style="margin: 0 0 6px;"><?php echo e($entrega ?? '—'); ?> · <?php echo e($operador['nombre']); ?></p>
                <div class="renglon"></div>
                <p class="gris" style="margin: 2px 0 0;">Firma</p>
            </td>
            <td>
                <h2 style="margin-top: 0;">Recibe</h2>
                <p class="gris" style="margin: 0;">Nombre</p>
                <div class="renglon"></div>
                <p class="gris" style="margin: 6px 0 0;">Cédula</p>
                <div class="renglon"></div>
                <p class="gris" style="margin: 6px 0 0;">Placa del vehículo</p>
                <div class="renglon"></div>
                <p class="gris" style="margin: 6px 0 0;">Firma</p>
                <div class="renglon"></div>
            </td>
        </tr>
    </table>
</body>
</html>
<?php /**PATH E:\Kosmos\resources\views/pdf/nota-entrega.blade.php ENDPATH**/ ?>