<?php use \App\Enums\EstadoOrdenSalida; ?>
<?php use \App\Support\Milesimas; ?>
<?php use \Illuminate\Support\Js; ?>

<?php $__env->startSection('titulo', $orden->consecutivo); ?>

<?php $__env->startSection('migas'); ?>
    Salida <span class="mx-1.5" aria-hidden="true">›</span>
    <a href="<?php echo e(route('ordenes-salida.index')); ?>" class="hover:underline">Órdenes de salida</a> <span class="mx-1.5" aria-hidden="true">›</span>
    <span class="font-medium text-slate-800"><?php echo e($orden->consecutivo); ?></span>
<?php $__env->stopSection(); ?>

<?php $__env->startSection('contenido'); ?>
    <?php
        $colores = [
            'PENDIENTE_PICKING'  => 'border-yellow-200 bg-yellow-50 text-yellow-800',
            'EN_PICKING'         => 'border-marca-600 bg-marca-50 text-marca-900',
            'DESPACHADO'         => 'border-green-200 bg-green-50 text-green-800',
            'DESPACHADO_PARCIAL' => 'border-acento-300 bg-white text-acento-800',
            'ANULADA'            => 'border-slate-200 bg-slate-100 text-slate-600',
        ];
        $porBl = $orden->detalles->groupBy('bl_id');
        $totalSeriales = $orden->detalles->sum(fn ($d) => $d->seriales->count());
        $completas = $orden->detalles->filter(fn ($d) => $d->estaCompleta())->count();
        $total = $orden->detalles->count();
        $pct = $total > 0 ? (int) round($completas * 100 / $total) : 0;
        $abrirAnular = $errors->has('motivo');
        $abrirCierre = $errors->has('motivo_cierre');
        $puedeDevolver = auth()->user()->can('devolver', $orden) && $conAvance;
        $puedeCerrar = auth()->user()->can('cerrarParcial', $orden) && $conAvance;
    ?>

    
    <?php if(session('limpiar_carrito')): ?>
        <div hidden x-data x-init="try { localStorage.removeItem(<?php echo e(Js::from('kosmos.salida.cliente.'.session('limpiar_carrito'))); ?>) } catch (e) {}"></div>
    <?php endif; ?>

    <div class="flex flex-wrap items-start justify-between gap-3">
        <div>
            <div class="flex flex-wrap items-center gap-3">
                <h1 class="font-mono text-2xl font-semibold tracking-tight"><?php echo e($orden->consecutivo); ?></h1>
                <span class="inline-flex rounded-full border px-2.5 py-0.5 text-xs font-medium <?php echo e($colores[$orden->estado->value] ?? ''); ?>"><?php echo e($orden->estado->etiqueta()); ?></span>
            </div>
            <p class="mt-1 text-sm text-slate-500">
                <?php echo e($orden->cliente->codigo_corto); ?> · <?php echo e($orden->cliente->razon_social); ?> · NIT <?php echo e($orden->cliente->nit); ?>

            </p>
        </div>

        <div class="flex flex-wrap gap-2.5">
        <?php if($orden->nota_entrega_path): ?>
            
            <a href="<?php echo e(route('ordenes-salida.nota', $orden)); ?>"
               class="inline-flex h-[42px] items-center gap-2 rounded-[10px] bg-marca-600 px-4 text-sm font-semibold text-white hover:bg-marca-700">
                <?php if (isset($component)) { $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6 = $component; } ?>
<?php if (isset($attributes)) { $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6 = $attributes; } ?>
<?php $component = Illuminate\View\AnonymousComponent::resolve(['view' => 'components.icono','data' => ['nombre' => 'abajo','class' => 'size-[18px]']] + (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag ? $attributes->all() : [])); ?>
<?php $component->withName('icono'); ?>
<?php if ($component->shouldRender()): ?>
<?php $__env->startComponent($component->resolveView(), $component->data()); ?>
<?php if (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag): ?>
<?php $attributes = $attributes->except(\Illuminate\View\AnonymousComponent::ignoredParameterNames()); ?>
<?php endif; ?>
<?php $component->withAttributes(['nombre' => 'abajo','class' => 'size-[18px]']); ?>
<?php echo $__env->renderComponent(); ?>
<?php endif; ?>
<?php if (isset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $attributes = $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?>
<?php if (isset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $component = $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?> Nota de Entrega
            </a>
        <?php endif; ?>
        <?php if($orden->estado->reservaMercancia()): ?>
            
            <a href="<?php echo e(route('ordenes-salida.lista-picking', $orden)); ?>"
               class="inline-flex h-[42px] items-center gap-2 rounded-[10px] border border-slate-300 bg-white px-4 text-sm font-medium hover:bg-slate-50">
                <?php if (isset($component)) { $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6 = $component; } ?>
<?php if (isset($attributes)) { $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6 = $attributes; } ?>
<?php $component = Illuminate\View\AnonymousComponent::resolve(['view' => 'components.icono','data' => ['nombre' => 'abajo','class' => 'size-[18px]']] + (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag ? $attributes->all() : [])); ?>
<?php $component->withName('icono'); ?>
<?php if ($component->shouldRender()): ?>
<?php $__env->startComponent($component->resolveView(), $component->data()); ?>
<?php if (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag): ?>
<?php $attributes = $attributes->except(\Illuminate\View\AnonymousComponent::ignoredParameterNames()); ?>
<?php endif; ?>
<?php $component->withAttributes(['nombre' => 'abajo','class' => 'size-[18px]']); ?>
<?php echo $__env->renderComponent(); ?>
<?php endif; ?>
<?php if (isset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $attributes = $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?>
<?php if (isset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $component = $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?> Lista de picking (PDF)
            </a>
        <?php endif; ?>
        <?php if (app(\Illuminate\Contracts\Auth\Access\Gate::class)->check('liberar', $orden)): ?>
            
            <form method="POST" action="<?php echo e(route('ordenes-salida.liberar', $orden)); ?>" x-data="{ enviando: false }"
                  @submit="if (! confirm('¿Liberar la orden? El operario actual la pierde y otro puede tomarla y continuar.')) { $event.preventDefault() } else { enviando = true }">
                <?php echo csrf_field(); ?>
                <?php echo method_field('PATCH'); ?>
                <button type="submit" :disabled="enviando"
                        class="inline-flex h-[42px] items-center gap-2 rounded-[10px] border border-slate-300 bg-white px-4 text-sm font-medium hover:bg-slate-50 disabled:opacity-50">
                    Liberar orden
                </button>
            </form>
        <?php endif; ?>
        <?php if($puedeCerrar): ?>
            <button type="button" x-data @click="$dispatch('abrir-cierre')"
                    class="inline-flex h-[42px] items-center gap-2 rounded-[10px] border border-acento-300 bg-white px-4 text-sm font-medium text-acento-800 hover:bg-slate-50">
                <?php if (isset($component)) { $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6 = $component; } ?>
<?php if (isset($attributes)) { $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6 = $attributes; } ?>
<?php $component = Illuminate\View\AnonymousComponent::resolve(['view' => 'components.icono','data' => ['nombre' => 'alerta','class' => 'size-[18px]']] + (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag ? $attributes->all() : [])); ?>
<?php $component->withName('icono'); ?>
<?php if ($component->shouldRender()): ?>
<?php $__env->startComponent($component->resolveView(), $component->data()); ?>
<?php if (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag): ?>
<?php $attributes = $attributes->except(\Illuminate\View\AnonymousComponent::ignoredParameterNames()); ?>
<?php endif; ?>
<?php $component->withAttributes(['nombre' => 'alerta','class' => 'size-[18px]']); ?>
<?php echo $__env->renderComponent(); ?>
<?php endif; ?>
<?php if (isset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $attributes = $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?>
<?php if (isset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $component = $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?> Cierre parcial
            </button>
        <?php endif; ?>
        <?php if (app(\Illuminate\Contracts\Auth\Access\Gate::class)->check('anular', $orden)): ?>
            <?php if(! $conAvance): ?>
                <button type="button" x-data @click="$dispatch('abrir-anular')"
                        class="inline-flex h-[42px] items-center gap-2 rounded-[10px] border border-red-300 bg-white px-4 text-sm font-medium text-red-700 hover:bg-red-50">
                    <?php if (isset($component)) { $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6 = $component; } ?>
<?php if (isset($attributes)) { $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6 = $attributes; } ?>
<?php $component = Illuminate\View\AnonymousComponent::resolve(['view' => 'components.icono','data' => ['nombre' => 'cerrar','class' => 'size-[18px]']] + (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag ? $attributes->all() : [])); ?>
<?php $component->withName('icono'); ?>
<?php if ($component->shouldRender()): ?>
<?php $__env->startComponent($component->resolveView(), $component->data()); ?>
<?php if (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag): ?>
<?php $attributes = $attributes->except(\Illuminate\View\AnonymousComponent::ignoredParameterNames()); ?>
<?php endif; ?>
<?php $component->withAttributes(['nombre' => 'cerrar','class' => 'size-[18px]']); ?>
<?php echo $__env->renderComponent(); ?>
<?php endif; ?>
<?php if (isset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $attributes = $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?>
<?php if (isset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $component = $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?> Anular orden
                </button>
            <?php endif; ?>
        <?php endif; ?>
        </div>
    </div>

    <?php if($puedeCerrar): ?>
        
        <form method="POST" action="<?php echo e(route('ordenes-salida.cierre-parcial', $orden)); ?>"
              x-data="{ abierto: <?php echo e(Js::from($abrirCierre)); ?>, enviando: false }" x-show="abierto" x-cloak
              @abrir-cierre.window="abierto = true; $nextTick(() => $refs.motivoCierre.focus())" @submit="enviando = true"
              class="flex max-w-[720px] flex-col gap-3 rounded-[14px] border border-acento-300 bg-white p-5">
            <?php echo csrf_field(); ?>
            <?php echo method_field('PATCH'); ?>
            <h2 class="text-[15px] font-semibold text-acento-800">¿Autorizar el cierre parcial de <?php echo e($orden->consecutivo); ?>?</h2>
            <ul class="list-disc pl-5 text-sm text-slate-600">
                <li>Sale solo lo confirmado en el picking. El despacho no se puede deshacer (RS-69).</li>
                <li>Lo no recogido se libera y vuelve a estar disponible.</li>
                <li>La orden queda DESPACHADA PARCIAL y la Nota muestra lo solicitado frente a lo despachado.</li>
            </ul>
            <div class="flex flex-col gap-1.5">
                <label for="motivo_cierre" class="text-sm font-medium">Motivo</label>
                <textarea id="motivo_cierre" name="motivo_cierre" x-ref="motivoCierre" rows="2" maxlength="500" required
                          class="rounded-[10px] border border-slate-300 px-3 py-2 text-[15px]"><?php echo e(old('motivo_cierre')); ?></textarea>
                <?php $__errorArgs = ['motivo_cierre'];
$__bag = $errors->getBag($__errorArgs[1] ?? 'default');
if ($__bag->has($__errorArgs[0])) :
if (isset($message)) { $__messageOriginal = $message; }
$message = $__bag->first($__errorArgs[0]); ?> <p class="text-sm text-red-700"><?php echo e($message); ?></p> <?php unset($message);
if (isset($__messageOriginal)) { $message = $__messageOriginal; }
endif;
unset($__errorArgs, $__bag); ?>
            </div>
            <div class="flex justify-end gap-2.5">
                <button type="button" @click="abierto = false" class="h-11 rounded-[10px] border border-slate-300 px-5 text-sm font-medium hover:bg-slate-50">Volver</button>
                <button type="submit" :disabled="enviando" class="h-11 rounded-[10px] bg-acento-800 px-5 text-sm font-semibold text-white disabled:opacity-50">Autorizar cierre parcial</button>
            </div>
        </form>
    <?php endif; ?>

    <?php if($puedeDevolver): ?>
        
        <form id="form-devolver" method="POST" action="<?php echo e(route('ordenes-salida.devolver', $orden)); ?>"
              x-data="{ enviando: false }" @submit="enviando = true"
              class="flex flex-wrap items-center justify-between gap-3 rounded-[14px] border border-slate-200 bg-white px-5 py-3.5">
            <?php echo csrf_field(); ?>
            <?php echo method_field('PATCH'); ?>
            <p class="text-sm text-slate-600">¿Alguna línea quedó mal confirmada? Márquela en la tabla y devuélvala a picking: vuelve a pendiente y el operario la recoge de nuevo.</p>
            <button type="submit" :disabled="enviando"
                    class="h-10 rounded-[10px] border border-slate-300 px-4 text-sm font-medium hover:bg-slate-50 disabled:opacity-50">Devolver líneas marcadas</button>
            <?php $__errorArgs = ['detalles'];
$__bag = $errors->getBag($__errorArgs[1] ?? 'default');
if ($__bag->has($__errorArgs[0])) :
if (isset($message)) { $__messageOriginal = $message; }
$message = $__bag->first($__errorArgs[0]); ?> <p class="w-full text-sm text-red-700"><?php echo e($message); ?></p> <?php unset($message);
if (isset($__messageOriginal)) { $message = $__messageOriginal; }
endif;
unset($__errorArgs, $__bag); ?>
        </form>
    <?php endif; ?>

    <?php if (app(\Illuminate\Contracts\Auth\Access\Gate::class)->check('anular', $orden)): ?>
        <?php if($conAvance): ?>
            <div class="flex items-start gap-2.5 rounded-[14px] border border-yellow-200 bg-yellow-50 p-4 text-sm text-yellow-900">
                <?php if (isset($component)) { $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6 = $component; } ?>
<?php if (isset($attributes)) { $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6 = $attributes; } ?>
<?php $component = Illuminate\View\AnonymousComponent::resolve(['view' => 'components.icono','data' => ['nombre' => 'info','class' => 'mt-px size-[18px]']] + (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag ? $attributes->all() : [])); ?>
<?php $component->withName('icono'); ?>
<?php if ($component->shouldRender()): ?>
<?php $__env->startComponent($component->resolveView(), $component->data()); ?>
<?php if (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag): ?>
<?php $attributes = $attributes->except(\Illuminate\View\AnonymousComponent::ignoredParameterNames()); ?>
<?php endif; ?>
<?php $component->withAttributes(['nombre' => 'info','class' => 'mt-px size-[18px]']); ?>
<?php echo $__env->renderComponent(); ?>
<?php endif; ?>
<?php if (isset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $attributes = $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?>
<?php if (isset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $component = $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?>
                <span>La orden ya tiene mercancía confirmada en el picking: no se puede anular (RS-64). El Supervisor puede devolver las líneas a picking (y luego anular) o autorizar un cierre parcial.</span>
            </div>
        <?php else: ?>
            
            <form method="POST" action="<?php echo e(route('ordenes-salida.anular', $orden)); ?>"
                  x-data="{ abierto: <?php echo e(Js::from($abrirAnular)); ?>, enviando: false }" x-show="abierto" x-cloak
                  @abrir-anular.window="abierto = true; $nextTick(() => $refs.motivo.focus())" @submit="enviando = true"
                  class="flex max-w-[720px] flex-col gap-3 rounded-[14px] border border-red-200 bg-white p-5">
                <?php echo csrf_field(); ?>
                <?php echo method_field('PATCH'); ?>
                <h2 class="text-[15px] font-semibold text-red-800">¿Anular la orden <?php echo e($orden->consecutivo); ?>?</h2>
                <ul class="list-disc pl-5 text-sm text-slate-600">
                    <li>Se liberan las reservas de todas las líneas y sus seriales.</li>
                    <li>La orden queda ANULADA: no se puede reabrir. Para corregirla, cree otra.</li>
                    <li>Queda en la bitácora con su motivo.</li>
                </ul>
                <div class="flex flex-col gap-1.5">
                    <label for="motivo" class="text-sm font-medium">Motivo</label>
                    <textarea id="motivo" name="motivo" x-ref="motivo" rows="2" maxlength="500" required
                              class="rounded-[10px] border border-slate-300 px-3 py-2 text-[15px]"><?php echo e(old('motivo')); ?></textarea>
                    <?php $__errorArgs = ['motivo'];
$__bag = $errors->getBag($__errorArgs[1] ?? 'default');
if ($__bag->has($__errorArgs[0])) :
if (isset($message)) { $__messageOriginal = $message; }
$message = $__bag->first($__errorArgs[0]); ?> <p class="text-sm text-red-700"><?php echo e($message); ?></p> <?php unset($message);
if (isset($__messageOriginal)) { $message = $__messageOriginal; }
endif;
unset($__errorArgs, $__bag); ?>
                </div>
                <div class="flex justify-end gap-2.5">
                    <button type="button" @click="abierto = false" class="h-11 rounded-[10px] border border-slate-300 px-5 text-sm font-medium hover:bg-slate-50">Volver</button>
                    <button type="submit" :disabled="enviando" class="h-11 rounded-[10px] bg-red-700 px-5 text-sm font-semibold text-white hover:bg-red-800 disabled:opacity-50">Anular orden</button>
                </div>
            </form>
        <?php endif; ?>
    <?php endif; ?>

    <div class="grid grid-cols-[repeat(auto-fit,minmax(200px,1fr))] gap-3.5">
        <div class="rounded-[14px] border border-slate-200 bg-white p-5">
            <p class="text-[13px] text-slate-500">Destinatario</p>
            <p class="mt-1 font-semibold"><?php echo e($orden->destinatario); ?></p>
        </div>
        <div class="rounded-[14px] border border-slate-200 bg-white p-5">
            <p class="text-[13px] text-slate-500">Fecha estimada</p>
            <p class="mt-1 text-xl font-semibold tabular-nums"><?php echo e($orden->fecha_estimada?->format('d/m/Y')); ?></p>
        </div>
        <div class="rounded-[14px] border border-slate-200 bg-white p-5">
            <p class="text-[13px] text-slate-500">Creó</p>
            <p class="mt-1 font-semibold"><?php echo e($orden->usuario?->nombre ?? '—'); ?></p>
            <p class="text-sm tabular-nums text-slate-500"><?php echo e($orden->created_at?->format('d/m/Y H:i')); ?></p>
        </div>
        <div class="rounded-[14px] border border-slate-200 bg-white p-5">
            <p class="text-[13px] text-slate-500">Picking</p>
            <p class="mt-1 font-semibold"><?php echo e($orden->operario?->nombre ?? 'Sin operario'); ?></p>
            <p class="text-sm tabular-nums text-slate-500"><?php echo e($completas); ?> de <?php echo e($total); ?> líneas completas · <?php echo e($totalSeriales); ?> seriales</p>
            <div class="mt-2 h-2 rounded-full bg-slate-100" role="progressbar" aria-valuenow="<?php echo e($pct); ?>" aria-valuemin="0" aria-valuemax="100">
                <div class="h-2 rounded-full bg-marca-600" style="width: <?php echo e($pct); ?>%"></div>
            </div>
        </div>
        <?php if($orden->despachado_at): ?>
            <div class="rounded-[14px] border border-slate-200 bg-white p-5">
                <p class="text-[13px] text-slate-500">Despachada</p>
                <p class="mt-1 text-xl font-semibold tabular-nums"><?php echo e($orden->despachado_at->format('d/m/Y H:i')); ?></p>
            </div>
        <?php endif; ?>
    </div>

    <?php if($orden->estado === EstadoOrdenSalida::ANULADA): ?>
        <div class="flex items-start gap-2.5 rounded-[14px] border border-slate-200 bg-slate-50 p-4 text-sm text-slate-700">
            <?php if (isset($component)) { $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6 = $component; } ?>
<?php if (isset($attributes)) { $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6 = $attributes; } ?>
<?php $component = Illuminate\View\AnonymousComponent::resolve(['view' => 'components.icono','data' => ['nombre' => 'info','class' => 'mt-px size-[18px]']] + (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag ? $attributes->all() : [])); ?>
<?php $component->withName('icono'); ?>
<?php if ($component->shouldRender()): ?>
<?php $__env->startComponent($component->resolveView(), $component->data()); ?>
<?php if (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag): ?>
<?php $attributes = $attributes->except(\Illuminate\View\AnonymousComponent::ignoredParameterNames()); ?>
<?php endif; ?>
<?php $component->withAttributes(['nombre' => 'info','class' => 'mt-px size-[18px]']); ?>
<?php echo $__env->renderComponent(); ?>
<?php endif; ?>
<?php if (isset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $attributes = $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?>
<?php if (isset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $component = $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?>
            <span><strong>Anulada.</strong> Motivo: <?php echo e($orden->motivo_anulacion); ?></span>
        </div>
    <?php endif; ?>

    <?php if($orden->estado === EstadoOrdenSalida::DESPACHADO_PARCIAL): ?>
        <div class="flex items-start gap-2.5 rounded-[14px] border border-acento-300 bg-white p-4 text-sm text-acento-800">
            <?php if (isset($component)) { $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6 = $component; } ?>
<?php if (isset($attributes)) { $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6 = $attributes; } ?>
<?php $component = Illuminate\View\AnonymousComponent::resolve(['view' => 'components.icono','data' => ['nombre' => 'alerta','class' => 'mt-px size-[18px]']] + (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag ? $attributes->all() : [])); ?>
<?php $component->withName('icono'); ?>
<?php if ($component->shouldRender()): ?>
<?php $__env->startComponent($component->resolveView(), $component->data()); ?>
<?php if (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag): ?>
<?php $attributes = $attributes->except(\Illuminate\View\AnonymousComponent::ignoredParameterNames()); ?>
<?php endif; ?>
<?php $component->withAttributes(['nombre' => 'alerta','class' => 'mt-px size-[18px]']); ?>
<?php echo $__env->renderComponent(); ?>
<?php endif; ?>
<?php if (isset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $attributes = $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?>
<?php if (isset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $component = $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?>
            <span><strong>Cierre parcial</strong> autorizado por <?php echo e($orden->cierreAutorizadoPor?->nombre ?? '—'); ?>. Motivo: <?php echo e($orden->motivo_cierre_parcial); ?></span>
        </div>
    <?php endif; ?>

    <?php $__empty_1 = true; $__currentLoopData = $porBl; $__env->addLoop($__currentLoopData); foreach($__currentLoopData as $detalles): $__env->incrementLoopIndices(); $loop = $__env->getLastLoop(); $__empty_1 = false; ?>
        <?php
            $bl = $detalles->first()->bl;
        ?>
        <section class="rounded-[14px] border border-slate-200 bg-white">
            <div class="flex flex-wrap items-center justify-between gap-2 border-b border-slate-200 px-5 py-3.5">
                <h2 class="text-[15px] font-semibold">BL <span class="font-mono"><?php echo e($bl->numero_bl); ?></span></h2>
                <span class="text-xs text-slate-500">Ingreso <?php echo e($bl->fecha_ingreso?->format('d/m/Y')); ?> · <?php echo e($detalles->count()); ?> líneas</span>
            </div>
            <div class="overflow-x-auto">
                <table class="w-full min-w-[960px] text-sm">
                    <thead>
                        <tr class="text-left text-xs uppercase tracking-wide text-slate-500">
                            <?php if($puedeDevolver): ?>
                                <th scope="col" class="px-4 py-3"><span class="sr-only">Devolver a picking</span></th>
                            <?php endif; ?>
                            <th scope="col" class="px-4 py-3 font-semibold">Bulto</th>
                            <th scope="col" class="px-4 py-3 font-semibold">Pallet · Bodega · Ubicación</th>
                            <th scope="col" class="px-4 py-3 font-semibold">Producto</th>
                            <th scope="col" class="px-4 py-3 font-semibold">Tipo</th>
                            <th scope="col" class="px-4 py-3 text-right font-semibold">Solicitada</th>
                            <th scope="col" class="px-4 py-3 text-right font-semibold">Confirmada</th>
                            <th scope="col" class="px-4 py-3 text-right font-semibold">Despachada</th>
                            <th scope="col" class="px-4 py-3 font-semibold">Seriales</th>
                        </tr>
                    </thead>
                    <tbody>
                    <?php $__currentLoopData = $detalles; $__env->addLoop($__currentLoopData); foreach($__currentLoopData as $detalle): $__env->incrementLoopIndices(); $loop = $__env->getLastLoop(); ?>
                        <?php
                            $linea = $detalle->bultoDetalle;
                            $pallet = $linea?->bulto?->pallet;
                            $lugar = $pallet?->ubicacion?->codigo ?? $pallet?->referencia_ubicacion;
                        ?>
                        <tr class="border-t border-slate-100 align-top">
                            <?php if($puedeDevolver): ?>
                                <td class="px-4 py-3">
                                    <?php if(Milesimas::de($detalle->cantidad_confirmada) > 0): ?>
                                        <input type="checkbox" name="detalles[]" value="<?php echo e($detalle->id); ?>" form="form-devolver"
                                               aria-label="Devolver a picking la línea de <?php echo e($linea?->bulto?->codigo); ?>" class="rounded border-slate-300">
                                    <?php endif; ?>
                                </td>
                            <?php endif; ?>
                            <td class="px-4 py-3 font-mono text-[13px] font-semibold"><?php echo e($linea?->bulto?->codigo ?? '—'); ?></td>
                            <td class="px-4 py-3 font-mono text-[13px]"><?php echo e($pallet?->codigo ?? '—'); ?> · <?php echo e($pallet?->bodega?->codigo ?? 'sin ubicar'); ?><?php echo e($lugar ? ' · '.$lugar : ''); ?></td>
                            <td class="px-4 py-3">
                                <span class="block font-mono text-[13px]"><?php echo e($linea?->producto?->sku); ?></span>
                                <span class="text-xs text-slate-500"><?php echo e($linea?->producto?->descripcion); ?></span>
                            </td>
                            <td class="px-4 py-3"><?php echo e($detalle->tipo_linea->etiqueta()); ?></td>
                            <td class="px-4 py-3 text-right tabular-nums"><?php echo e($detalle->cantidad_solicitada); ?> <span class="text-xs text-slate-500"><?php echo e($linea?->producto?->unidad_medida?->value); ?></span></td>
                            <td class="<?php echo \Illuminate\Support\Arr::toCssClasses(['px-4 py-3 text-right tabular-nums', 'font-semibold text-acento-800' => $detalle->estaCorta(), 'text-green-800' => $detalle->estaCompleta()]); ?>">
                                <?php echo e($detalle->cantidad_confirmada); ?>

                                <?php if($detalle->estaCorta()): ?>
                                    <span class="block text-xs">corta: faltan <?php echo e($detalle->pendiente); ?></span>
                                <?php endif; ?>
                            </td>
                            <td class="px-4 py-3 text-right tabular-nums"><?php echo e(Milesimas::de($detalle->cantidad_despachada) > 0 ? $detalle->cantidad_despachada : '—'); ?></td>
                            <td class="px-4 py-3">
                                <?php if($detalle->seriales->isEmpty()): ?>
                                    <span class="text-slate-400">—</span>
                                <?php else: ?>
                                    <details>
                                        <summary class="cursor-pointer text-marca-600"><?php echo e($detalle->seriales->where('confirmado', true)->count()); ?> / <?php echo e($detalle->seriales->count()); ?> confirmados</summary>
                                        <ul class="mt-1.5 flex flex-col gap-0.5 font-mono text-[12px]">
                                            <?php $__currentLoopData = $detalle->seriales; $__env->addLoop($__currentLoopData); foreach($__currentLoopData as $fila): $__env->incrementLoopIndices(); $loop = $__env->getLastLoop(); ?>
                                                <li class="<?php echo \Illuminate\Support\Arr::toCssClasses(['text-green-800' => $fila->confirmado, 'text-slate-600' => ! $fila->confirmado]); ?>"><?php echo e($fila->serial?->codigo); ?><?php echo e($fila->confirmado ? ' ✓' : ''); ?></li>
                                            <?php endforeach; $__env->popLoop(); $loop = $__env->getLastLoop(); ?>
                                        </ul>
                                    </details>
                                <?php endif; ?>
                            </td>
                        </tr>
                    <?php endforeach; $__env->popLoop(); $loop = $__env->getLastLoop(); ?>
                    </tbody>
                </table>
            </div>
        </section>
    <?php endforeach; $__env->popLoop(); $loop = $__env->getLastLoop(); if ($__empty_1): ?>
        <p class="rounded-[14px] border border-slate-200 bg-white p-8 text-center text-sm text-slate-500">La orden no tiene líneas.</p>
    <?php endif; ?>
<?php $__env->stopSection(); ?>

<?php echo $__env->make('layouts.app', array_diff_key(get_defined_vars(), ['__data' => 1, '__path' => 1]))->render(); ?><?php /**PATH E:\Kosmos\resources\views/ordenes-salida/show.blade.php ENDPATH**/ ?>