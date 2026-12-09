@extends('layouts.app')

@use('App\Models\OrdenSalida')

@section('titulo', 'Órdenes de salida')

@section('migas')
    Salida <span class="mx-1.5" aria-hidden="true">›</span>
    <span class="font-medium text-slate-800">Órdenes de salida</span>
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
    @endphp

    <div class="flex flex-wrap items-start justify-between gap-3">
        <div>
            <h1 class="text-2xl font-semibold tracking-tight">Órdenes de salida</h1>
            <p class="mt-1 text-sm text-slate-500">Solo sale mercancía legalizada. Al generar la orden se reserva; el operario la recoge con la app y el despacho genera la Nota de Entrega.</p>
        </div>
        @can('create', OrdenSalida::class)
            <a href="{{ route('ordenes-salida.create') }}"
               class="inline-flex h-[42px] items-center gap-2 rounded-[10px] bg-marca-600 px-4 text-sm font-semibold text-white hover:bg-marca-700">
                <x-icono nombre="check" class="size-[18px]" /> Nueva orden de salida
            </a>
        @endcan
    </div>

    <form method="GET" action="{{ route('ordenes-salida.index') }}" class="flex flex-wrap items-end gap-3 rounded-[14px] border border-slate-200 bg-white p-5">
        <div class="flex min-w-64 flex-1 flex-col gap-1.5">
            <label for="q" class="text-sm font-medium">Buscar</label>
            <input id="q" name="q" type="search" value="{{ request('q') }}" maxlength="60" placeholder="OS, destinatario o BL"
                   class="h-[46px] rounded-[10px] border border-slate-300 px-3 text-[15px]">
        </div>
        <div class="flex min-w-56 flex-col gap-1.5">
            <label for="cliente_id" class="text-sm font-medium">Cliente</label>
            <select id="cliente_id" name="cliente_id" class="h-[46px] rounded-[10px] border border-slate-300 bg-white px-3 text-[15px]">
                <option value="">Todos</option>
                @foreach ($clientes as $cliente)
                    <option value="{{ $cliente->id }}" @selected((string) request('cliente_id') === (string) $cliente->id)>{{ $cliente->codigo_corto }} · {{ $cliente->razon_social }}</option>
                @endforeach
            </select>
        </div>
        <div class="flex min-w-48 flex-col gap-1.5">
            <label for="estado" class="text-sm font-medium">Estado</label>
            <select id="estado" name="estado" class="h-[46px] rounded-[10px] border border-slate-300 bg-white px-3 text-[15px]">
                <option value="">Todos</option>
                @foreach ($estados as $valor => $etiqueta)
                    <option value="{{ $valor }}" @selected(request('estado') === $valor)>{{ $etiqueta }}</option>
                @endforeach
            </select>
        </div>
        <button type="submit" class="h-[46px] rounded-[10px] bg-slate-800 px-5 text-sm font-medium text-white hover:bg-slate-700">Filtrar</button>
        @if (request()->hasAny(['q', 'cliente_id', 'estado']))
            <a href="{{ route('ordenes-salida.index') }}" class="inline-flex h-[46px] items-center rounded-[10px] border border-slate-300 px-4 text-sm font-medium hover:bg-slate-50">Limpiar</a>
        @endif
    </form>

    <div class="rounded-[14px] border border-slate-200 bg-white">
        <div class="overflow-x-auto">
            <table class="w-full min-w-[960px] text-sm">
                <thead>
                    <tr class="text-left text-xs uppercase tracking-wide text-slate-500">
                        <th scope="col" class="px-4 py-3 font-semibold">Orden</th>
                        <th scope="col" class="px-4 py-3 font-semibold">Creada</th>
                        <th scope="col" class="px-4 py-3 font-semibold">Cliente</th>
                        <th scope="col" class="px-4 py-3 font-semibold">Destinatario</th>
                        <th scope="col" class="px-4 py-3 font-semibold">Fecha estimada</th>
                        <th scope="col" class="px-4 py-3 text-right font-semibold">Líneas</th>
                        <th scope="col" class="px-4 py-3 font-semibold">Estado</th>
                        <th scope="col" class="px-4 py-3 font-semibold">Operario</th>
                    </tr>
                </thead>
                <tbody>
                @forelse ($ordenes as $orden)
                    <tr class="border-t border-slate-100 hover:bg-slate-50">
                        <td class="px-4 py-3">
                            <a href="{{ route('ordenes-salida.show', $orden) }}" class="font-mono text-[13px] font-semibold text-marca-600 hover:underline">{{ $orden->consecutivo }}</a>
                        </td>
                        <td class="px-4 py-3 tabular-nums">
                            <span class="block">{{ $orden->created_at?->format('d/m/Y H:i') }}</span>
                            <span class="text-xs text-slate-500">{{ $orden->usuario?->nombre }}</span>
                        </td>
                        <td class="px-4 py-3">
                            <span class="font-mono text-[13px]">{{ $orden->cliente->codigo_corto }}</span>
                            <span class="text-xs text-slate-500">· {{ $orden->cliente->razon_social }}</span>
                        </td>
                        <td class="px-4 py-3">{{ $orden->destinatario }}</td>
                        <td class="px-4 py-3 tabular-nums">{{ $orden->fecha_estimada?->format('d/m/Y') }}</td>
                        <td class="px-4 py-3 text-right tabular-nums">{{ $orden->detalles_count }}</td>
                        <td class="px-4 py-3">
                            <span class="inline-flex rounded-full border px-2.5 py-0.5 text-xs font-medium {{ $colores[$orden->estado->value] ?? '' }}">{{ $orden->estado->etiqueta() }}</span>
                        </td>
                        <td class="px-4 py-3">{{ $orden->operario?->nombre ?? '—' }}</td>
                    </tr>
                @empty
                    <tr>
                        <td colspan="8" class="px-4 py-10 text-center text-sm text-slate-500">No hay órdenes de salida con estos filtros.</td>
                    </tr>
                @endforelse
                </tbody>
            </table>
        </div>
    </div>

    {{ $ordenes->links() }}
@endsection
