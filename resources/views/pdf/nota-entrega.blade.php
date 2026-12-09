<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="utf-8">
    <title>{{ $nota }}</title>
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
    <div class="pie">{{ $nota }} · Documento generado por Kosmos WMS al momento del despacho. Es inmutable: toda reimpresión entrega este mismo archivo.</div>

    <table class="encabezado">
        <tr>
            <td style="width: 60%;">
                <h1>NOTA DE ENTREGA</h1>
                <p style="margin: 4px 0 0;"><strong>{{ $operador['nombre'] }}</strong>@if ($operador['nit']) · NIT {{ $operador['nit'] }}@endif</p>
                <p class="gris" style="margin: 2px 0 0;">Operador logístico · Zona Franca</p>
            </td>
            <td style="width: 40%;">
                <div class="marco">
                    <p style="margin: 0;"><strong>N.º</strong> <span class="mono">{{ $nota }}</span></p>
                    <p style="margin: 2px 0 0;"><strong>Orden de salida</strong> <span class="mono">{{ $orden->consecutivo }}</span></p>
                    <p style="margin: 2px 0 0;"><strong>Fecha del despacho</strong> {{ $fecha }}</p>
                    <p style="margin: 2px 0 0;"><strong>Estado</strong> {{ $orden->estado->etiqueta() }}</p>
                </div>
            </td>
        </tr>
    </table>

    <table class="datos" style="margin-top: 10px;">
        <tr>
            <td class="etiqueta">Cliente</td>
            <td>{{ $orden->cliente->razon_social }} · NIT {{ $orden->cliente->nit }}</td>
            <td class="etiqueta">Destinatario</td>
            <td>{{ $orden->destinatario }}</td>
        </tr>
    </table>

    @if ($parcial)
        <div class="aviso">
            <strong>Cierre parcial</strong> autorizado por {{ $autorizo ?? '—' }}. Motivo: {{ $orden->motivo_cierre_parcial }}.
            Se muestra lo solicitado frente a lo despachado; lo no despachado volvió a quedar disponible en bodega.
        </div>
    @endif

    @foreach ($bls as $bl)
        <h2>BL <span class="mono">{{ $bl['numero_bl'] }}</span></h2>
        <table class="lineas">
            <thead>
                <tr>
                    <th style="width: 16%;">Bulto</th>
                    <th style="width: 14%;">Pallet</th>
                    <th>Producto</th>
                    <th style="width: 10%;">Tipo</th>
                    @if ($parcial)
                        <th class="num" style="width: 10%;">Solicitado</th>
                    @endif
                    <th class="num" style="width: 10%;">Despachado</th>
                    <th style="width: 5%;">Und.</th>
                </tr>
            </thead>
            <tbody>
                @foreach ($bl['lineas'] as $linea)
                    <tr>
                        <td class="mono">{{ $linea['bulto'] }}</td>
                        <td class="mono">{{ $linea['pallet'] }}</td>
                        <td>
                            <span class="mono">{{ $linea['sku'] }}</span> · {{ $linea['descripcion'] }}
                            @if ($linea['seriales'] !== [])
                                <br><span class="gris">Seriales ({{ count($linea['seriales']) }}):</span> <span class="mono">{{ implode(', ', $linea['seriales']) }}</span>
                            @endif
                        </td>
                        <td>{{ $linea['tipo'] }}</td>
                        @if ($parcial)
                            <td class="num">{{ $linea['solicitado'] }}</td>
                        @endif
                        <td @class(['num', 'falto' => $parcial && $linea['falto']])>{{ $linea['despachado'] }}</td>
                        <td>{{ $linea['unidad'] }}</td>
                    </tr>
                @endforeach
                <tr class="subtotal">
                    <td colspan="4">Subtotal BL {{ $bl['numero_bl'] }}</td>
                    @if ($parcial)
                        <td class="num">{{ $bl['solicitado'] }}</td>
                    @endif
                    <td class="num" colspan="2">{{ $bl['despachado'] }}</td>
                </tr>
            </tbody>
        </table>
    @endforeach

    <table class="datos" style="margin-top: 12px;">
        <tr>
            <td class="etiqueta">Total despachado</td>
            <td><strong>{{ $despachado }}</strong>@if ($seriales > 0) · {{ $seriales }} seriales @endif</td>
            @if ($parcial)
                <td class="etiqueta">Total solicitado</td>
                <td>{{ $solicitado }}</td>
            @endif
        </tr>
    </table>

    <table class="firmas" style="margin-top: 26px;">
        <tr>
            <td>
                <h2 style="margin-top: 0;">Entrega</h2>
                <p style="margin: 0 0 6px;">{{ $entrega ?? '—' }} · {{ $operador['nombre'] }}</p>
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
