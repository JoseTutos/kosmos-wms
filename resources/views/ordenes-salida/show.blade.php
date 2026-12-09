@extends('layouts.app')

@use('App\Enums\EstadoOrdenSalida')
@use('App\Support\Milesimas')
@use('Illuminate\Support\Js')

@section('titulo', $orden->consecutivo)

@section('migas')
    Salida <span class="mx-1.5" aria-hidden="true">›</span>
    <a href="{{ route('ordenes-salida.index') }}" class="hover:underline">Órdenes de salida</a> <span class="mx-1.5" aria-hidden="true">›</span>
    <span class="font-medium text-slate-800">{{ $orden->consecutivo }}</span>
@endsection

@section('contenido')
    @php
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
    @endphp

    {{-- O7: la orden quedó generada; se borra el carrito guardado en este navegador --}}
    @if (session('limpiar_carrito'))
        <div hidden x-data x-init="try { localStorage.removeItem({{ Js::from('kosmos.salida.cliente.'.session('limpiar_carrito')) }}) } catch (e) {}"></div>
    @endif

    <div class="flex flex-wrap items-start justify-between gap-3">
        <div>
            <div class="flex flex-wrap items-center gap-3">
                <h1 class="font-mono text-2xl font-semibold tracking-tight">{{ $orden->consecutivo }}</h1>
                <span class="inline-flex rounded-full border px-2.5 py-0.5 text-xs font-medium {{ $colores[$orden->estado->value] ?? '' }}">{{ $orden->estado->etiqueta() }}</span>
            </div>
            <p class="mt-1 text-sm text-slate-500">
                {{ $orden->cliente->codigo_corto }} · {{ $orden->cliente->razon_social }} · NIT {{ $orden->cliente->nit }}
            </p>
        </div>

        <div class="flex flex-wrap gap-2.5">
        @if ($orden->nota_entrega_path)
            {{-- P12: reimprimir = descargar el mismo archivo --}}
            <a href="{{ route('ordenes-salida.nota', $orden) }}"
               class="inline-flex h-[42px] items-center gap-2 rounded-[10px] bg-marca-600 px-4 text-sm font-semibold text-white hover:bg-marca-700">
                <x-icono nombre="abajo" class="size-[18px]" /> Nota de Entrega
            </a>
        @endif
        @if ($orden->estado->reservaMercancia())
            {{-- O13: apoyo para recorrer la bodega; no es documento de salida --}}
            <a href="{{ route('ordenes-salida.lista-picking', $orden) }}"
               class="inline-flex h-[42px] items-center gap-2 rounded-[10px] border border-slate-300 bg-white px-4 text-sm font-medium hover:bg-slate-50">
                <x-icono nombre="abajo" class="size-[18px]" /> Lista de picking (PDF)
            </a>
        @endif
        @can('liberar', $orden)
            {{-- P3: vuelve a PENDIENTE_PICKING sin operario; conserva el avance --}}
            <form method="POST" action="{{ route('ordenes-salida.liberar', $orden) }}" x-data="{ enviando: false }"
                  @submit="if (! confirm('¿Liberar la orden? El operario actual la pierde y otro puede tomarla y continuar.')) { $event.preventDefault() } else { enviando = true }">
                @csrf
                @method('PATCH')
                <button type="submit" :disabled="enviando"
                        class="inline-flex h-[42px] items-center gap-2 rounded-[10px] border border-slate-300 bg-white px-4 text-sm font-medium hover:bg-slate-50 disabled:opacity-50">
                    Liberar orden
                </button>
            </form>
        @endcan
        @if ($puedeCerrar)
            <button type="button" x-data @click="$dispatch('abrir-cierre')"
                    class="inline-flex h-[42px] items-center gap-2 rounded-[10px] border border-acento-300 bg-white px-4 text-sm font-medium text-acento-800 hover:bg-slate-50">
                <x-icono nombre="alerta" class="size-[18px]" /> Cierre parcial
            </button>
        @endif
        @can('anular', $orden)
            @if (! $conAvance)
                <button type="button" x-data @click="$dispatch('abrir-anular')"
                        class="inline-flex h-[42px] items-center gap-2 rounded-[10px] border border-red-300 bg-white px-4 text-sm font-medium text-red-700 hover:bg-red-50">
                    <x-icono nombre="cerrar" class="size-[18px]" /> Anular orden
                </button>
            @endif
        @endcan
        </div>
    </div>

    @if ($puedeCerrar)
        {{-- P9: el Supervisor autoriza; el sistema despacha lo confirmado y libera la reserva de lo no recogido --}}
        <form method="POST" action="{{ route('ordenes-salida.cierre-parcial', $orden) }}"
              x-data="{ abierto: {{ Js::from($abrirCierre) }}, enviando: false }" x-show="abierto" x-cloak
              @abrir-cierre.window="abierto = true; $nextTick(() => $refs.motivoCierre.focus())" @submit="enviando = true"
              class="flex max-w-[720px] flex-col gap-3 rounded-[14px] border border-acento-300 bg-white p-5">
            @csrf
            @method('PATCH')
            <h2 class="text-[15px] font-semibold text-acento-800">¿Autorizar el cierre parcial de {{ $orden->consecutivo }}?</h2>
            <ul class="list-disc pl-5 text-sm text-slate-600">
                <li>Sale solo lo confirmado en el picking. El despacho no se puede deshacer (RS-69).</li>
                <li>Lo no recogido se libera y vuelve a estar disponible.</li>
                <li>La orden queda DESPACHADA PARCIAL y la Nota muestra lo solicitado frente a lo despachado.</li>
            </ul>
            <div class="flex flex-col gap-1.5">
                <label for="motivo_cierre" class="text-sm font-medium">Motivo</label>
                <textarea id="motivo_cierre" name="motivo_cierre" x-ref="motivoCierre" rows="2" maxlength="500" required
                          class="rounded-[10px] border border-slate-300 px-3 py-2 text-[15px]">{{ old('motivo_cierre') }}</textarea>
                @error('motivo_cierre') <p class="text-sm text-red-700">{{ $message }}</p> @enderror
            </div>
            <div class="flex justify-end gap-2.5">
                <button type="button" @click="abierto = false" class="h-11 rounded-[10px] border border-slate-300 px-5 text-sm font-medium hover:bg-slate-50">Volver</button>
                <button type="submit" :disabled="enviando" class="h-11 rounded-[10px] bg-acento-800 px-5 text-sm font-semibold text-white disabled:opacity-50">Autorizar cierre parcial</button>
            </div>
        </form>
    @endif

    @if ($puedeDevolver)
        {{-- P10: las casillas de las líneas usan form="form-devolver" --}}
        <form id="form-devolver" method="POST" action="{{ route('ordenes-salida.devolver', $orden) }}"
              x-data="{ enviando: false }" @submit="enviando = true"
              class="flex flex-wrap items-center justify-between gap-3 rounded-[14px] border border-slate-200 bg-white px-5 py-3.5">
            @csrf
            @method('PATCH')
            <p class="text-sm text-slate-600">¿Alguna línea quedó mal confirmada? Márquela en la tabla y devuélvala a picking: vuelve a pendiente y el operario la recoge de nuevo.</p>
            <button type="submit" :disabled="enviando"
                    class="h-10 rounded-[10px] border border-slate-300 px-4 text-sm font-medium hover:bg-slate-50 disabled:opacity-50">Devolver líneas marcadas</button>
            @error('detalles') <p class="w-full text-sm text-red-700">{{ $message }}</p> @enderror
        </form>
    @endif

    @can('anular', $orden)
        @if ($conAvance)
            <div class="flex items-start gap-2.5 rounded-[14px] border border-yellow-200 bg-yellow-50 p-4 text-sm text-yellow-900">
                <x-icono nombre="info" class="mt-px size-[18px]" />
                <span>La orden ya tiene mercancía confirmada en el picking: no se puede anular (RS-64). El Supervisor puede devolver las líneas a picking (y luego anular) o autorizar un cierre parcial.</span>
            </div>
        @else
            {{-- O11: anular exige motivo y libera todas las reservas --}}
            <form method="POST" action="{{ route('ordenes-salida.anular', $orden) }}"
                  x-data="{ abierto: {{ Js::from($abrirAnular) }}, enviando: false }" x-show="abierto" x-cloak
                  @abrir-anular.window="abierto = true; $nextTick(() => $refs.motivo.focus())" @submit="enviando = true"
                  class="flex max-w-[720px] flex-col gap-3 rounded-[14px] border border-red-200 bg-white p-5">
                @csrf
                @method('PATCH')
                <h2 class="text-[15px] font-semibold text-red-800">¿Anular la orden {{ $orden->consecutivo }}?</h2>
                <ul class="list-disc pl-5 text-sm text-slate-600">
                    <li>Se liberan las reservas de todas las líneas y sus seriales.</li>
                    <li>La orden queda ANULADA: no se puede reabrir. Para corregirla, cree otra.</li>
                    <li>Queda en la bitácora con su motivo.</li>
                </ul>
                <div class="flex flex-col gap-1.5">
                    <label for="motivo" class="text-sm font-medium">Motivo</label>
                    <textarea id="motivo" name="motivo" x-ref="motivo" rows="2" maxlength="500" required
                              class="rounded-[10px] border border-slate-300 px-3 py-2 text-[15px]">{{ old('motivo') }}</textarea>
                    @error('motivo') <p class="text-sm text-red-700">{{ $message }}</p> @enderror
                </div>
                <div class="flex justify-end gap-2.5">
                    <button type="button" @click="abierto = false" class="h-11 rounded-[10px] border border-slate-300 px-5 text-sm font-medium hover:bg-slate-50">Volver</button>
                    <button type="submit" :disabled="enviando" class="h-11 rounded-[10px] bg-red-700 px-5 text-sm font-semibold text-white hover:bg-red-800 disabled:opacity-50">Anular orden</button>
                </div>
            </form>
        @endif
    @endcan

    <div class="grid grid-cols-[repeat(auto-fit,minmax(200px,1fr))] gap-3.5">
        <div class="rounded-[14px] border border-slate-200 bg-white p-5">
            <p class="text-[13px] text-slate-500">Destinatario</p>
            <p class="mt-1 font-semibold">{{ $orden->destinatario }}</p>
        </div>
        <div class="rounded-[14px] border border-slate-200 bg-white p-5">
            <p class="text-[13px] text-slate-500">Fecha estimada</p>
            <p class="mt-1 text-xl font-semibold tabular-nums">{{ $orden->fecha_estimada?->format('d/m/Y') }}</p>
        </div>
        <div class="rounded-[14px] border border-slate-200 bg-white p-5">
            <p class="text-[13px] text-slate-500">Creó</p>
            <p class="mt-1 font-semibold">{{ $orden->usuario?->nombre ?? '—' }}</p>
            <p class="text-sm tabular-nums text-slate-500">{{ $orden->created_at?->format('d/m/Y H:i') }}</p>
        </div>
        <div class="rounded-[14px] border border-slate-200 bg-white p-5">
            <p class="text-[13px] text-slate-500">Picking</p>
            <p class="mt-1 font-semibold">{{ $orden->operario?->nombre ?? 'Sin operario' }}</p>
            <p class="text-sm tabular-nums text-slate-500">{{ $completas }} de {{ $total }} líneas completas · {{ $totalSeriales }} seriales</p>
            <div class="mt-2 h-2 rounded-full bg-slate-100" role="progressbar" aria-valuenow="{{ $pct }}" aria-valuemin="0" aria-valuemax="100">
                <div class="h-2 rounded-full bg-marca-600" style="width: {{ $pct }}%"></div>
            </div>
        </div>
        @if ($orden->despachado_at)
            <div class="rounded-[14px] border border-slate-200 bg-white p-5">
                <p class="text-[13px] text-slate-500">Despachada</p>
                <p class="mt-1 text-xl font-semibold tabular-nums">{{ $orden->despachado_at->format('d/m/Y H:i') }}</p>
            </div>
        @endif
    </div>

    @if ($orden->estado === EstadoOrdenSalida::ANULADA)
        <div class="flex items-start gap-2.5 rounded-[14px] border border-slate-200 bg-slate-50 p-4 text-sm text-slate-700">
            <x-icono nombre="info" class="mt-px size-[18px]" />
            <span><strong>Anulada.</strong> Motivo: {{ $orden->motivo_anulacion }}</span>
        </div>
    @endif

    @if ($orden->estado === EstadoOrdenSalida::DESPACHADO_PARCIAL)
        <div class="flex items-start gap-2.5 rounded-[14px] border border-acento-300 bg-white p-4 text-sm text-acento-800">
            <x-icono nombre="alerta" class="mt-px size-[18px]" />
            <span><strong>Cierre parcial</strong> autorizado por {{ $orden->cierreAutorizadoPor?->nombre ?? '—' }}. Motivo: {{ $orden->motivo_cierre_parcial }}</span>
        </div>
    @endif

    @forelse ($porBl as $detalles)
        @php
            $bl = $detalles->first()->bl;
        @endphp
        <section class="rounded-[14px] border border-slate-200 bg-white">
            <div class="flex flex-wrap items-center justify-between gap-2 border-b border-slate-200 px-5 py-3.5">
                <h2 class="text-[15px] font-semibold">BL <span class="font-mono">{{ $bl->numero_bl }}</span></h2>
                <span class="text-xs text-slate-500">Ingreso {{ $bl->fecha_ingreso?->format('d/m/Y') }} · {{ $detalles->count() }} líneas</span>
            </div>
            <div class="overflow-x-auto">
                <table class="w-full min-w-[960px] text-sm">
                    <thead>
                        <tr class="text-left text-xs uppercase tracking-wide text-slate-500">
                            @if ($puedeDevolver)
                                <th scope="col" class="px-4 py-3"><span class="sr-only">Devolver a picking</span></th>
                            @endif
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
                    @foreach ($detalles as $detalle)
                        @php
                            $linea = $detalle->bultoDetalle;
                            $pallet = $linea?->bulto?->pallet;
                            $lugar = $pallet?->ubicacion?->codigo ?? $pallet?->referencia_ubicacion;
                        @endphp
                        <tr class="border-t border-slate-100 align-top">
                            @if ($puedeDevolver)
                                <td class="px-4 py-3">
                                    @if (Milesimas::de($detalle->cantidad_confirmada) > 0)
                                        <input type="checkbox" name="detalles[]" value="{{ $detalle->id }}" form="form-devolver"
                                               aria-label="Devolver a picking la línea de {{ $linea?->bulto?->codigo }}" class="rounded border-slate-300">
                                    @endif
                                </td>
                            @endif
                            <td class="px-4 py-3 font-mono text-[13px] font-semibold">{{ $linea?->bulto?->codigo ?? '—' }}</td>
                            <td class="px-4 py-3 font-mono text-[13px]">{{ $pallet?->codigo ?? '—' }} · {{ $pallet?->bodega?->codigo ?? 'sin ubicar' }}{{ $lugar ? ' · '.$lugar : '' }}</td>
                            <td class="px-4 py-3">
                                <span class="block font-mono text-[13px]">{{ $linea?->producto?->sku }}</span>
                                <span class="text-xs text-slate-500">{{ $linea?->producto?->descripcion }}</span>
                            </td>
                            <td class="px-4 py-3">{{ $detalle->tipo_linea->etiqueta() }}</td>
                            <td class="px-4 py-3 text-right tabular-nums">{{ $detalle->cantidad_solicitada }} <span class="text-xs text-slate-500">{{ $linea?->producto?->unidad_medida?->value }}</span></td>
                            <td @class(['px-4 py-3 text-right tabular-nums', 'font-semibold text-acento-800' => $detalle->estaCorta(), 'text-green-800' => $detalle->estaCompleta()])>
                                {{ $detalle->cantidad_confirmada }}
                                @if ($detalle->estaCorta())
                                    <span class="block text-xs">corta: faltan {{ $detalle->pendiente }}</span>
                                @endif
                            </td>
                            <td class="px-4 py-3 text-right tabular-nums">{{ Milesimas::de($detalle->cantidad_despachada) > 0 ? $detalle->cantidad_despachada : '—' }}</td>
                            <td class="px-4 py-3">
                                @if ($detalle->seriales->isEmpty())
                                    <span class="text-slate-400">—</span>
                                @else
                                    <details>
                                        <summary class="cursor-pointer text-marca-600">{{ $detalle->seriales->where('confirmado', true)->count() }} / {{ $detalle->seriales->count() }} confirmados</summary>
                                        <ul class="mt-1.5 flex flex-col gap-0.5 font-mono text-[12px]">
                                            @foreach ($detalle->seriales as $fila)
                                                <li @class(['text-green-800' => $fila->confirmado, 'text-slate-600' => ! $fila->confirmado])>{{ $fila->serial?->codigo }}{{ $fila->confirmado ? ' ✓' : '' }}</li>
                                            @endforeach
                                        </ul>
                                    </details>
                                @endif
                            </td>
                        </tr>
                    @endforeach
                    </tbody>
                </table>
            </div>
        </section>
    @empty
        <p class="rounded-[14px] border border-slate-200 bg-white p-8 text-center text-sm text-slate-500">La orden no tiene líneas.</p>
    @endforelse
@endsection
