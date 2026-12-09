<?php use \Illuminate\Support\Js; ?>

<?php $__env->startSection('titulo', 'Nueva orden de salida'); ?>

<?php $__env->startSection('migas'); ?>
    Salida <span class="mx-1.5" aria-hidden="true">›</span>
    <a href="<?php echo e(route('ordenes-salida.index')); ?>" class="hover:underline">Órdenes de salida</a> <span class="mx-1.5" aria-hidden="true">›</span>
    <span class="font-medium text-slate-800">Nueva</span>
<?php $__env->stopSection(); ?>

<?php $__env->startSection('contenido'); ?>
    <?php
        $errorCarrito = $errors->first('items') ?: $errors->first('items.*');
        $config = $cliente ? [
            'clienteId' => $cliente->id,
            'bls'       => $bls,
            'hoy'       => $hoy,
            'anterior'  => [
                'destinatario' => old('destinatario', ''),
                'fecha'        => old('fecha_estimada', ''),
            ],
        ] : null;
    ?>

    <div>
        <h1 class="text-2xl font-semibold tracking-tight">Nueva orden de salida</h1>
        <p class="mt-1 text-sm text-slate-500">Solo aparece mercancía legalizada y disponible, en pallets ubicados. Al generar la orden la mercancía queda reservada para el picking.</p>
    </div>

    
    <form method="GET" action="<?php echo e(route('ordenes-salida.create')); ?>" class="flex flex-wrap items-end gap-3 rounded-[14px] border border-slate-200 bg-white p-5">
        <div class="flex min-w-72 flex-1 flex-col gap-1.5">
            <label for="cliente" class="text-sm font-medium">1. Cliente</label>
            <select id="cliente" name="cliente" required class="h-[46px] rounded-[10px] border border-slate-300 bg-white px-3 text-[15px]">
                <option value="">Seleccione un cliente con mercancía disponible…</option>
                <?php $__currentLoopData = $clientes; $__env->addLoop($__currentLoopData); foreach($__currentLoopData as $opcion): $__env->incrementLoopIndices(); $loop = $__env->getLastLoop(); ?>
                    <option value="<?php echo e($opcion->id); ?>" <?php if($cliente?->id === $opcion->id): echo 'selected'; endif; ?>><?php echo e($opcion->codigo_corto); ?> · <?php echo e($opcion->razon_social); ?></option>
                <?php endforeach; $__env->popLoop(); $loop = $__env->getLastLoop(); ?>
            </select>
            <?php if($clientes->isEmpty()): ?>
                <span class="text-xs text-slate-500">Ningún cliente activo tiene mercancía legalizada disponible para despachar.</span>
            <?php endif; ?>
            <?php if($clienteNoValido): ?>
                <span class="text-xs text-red-700">El cliente está inactivo o no tiene mercancía legalizada disponible para despachar (EX-04).</span>
            <?php endif; ?>
        </div>
        <button type="submit" class="h-[46px] rounded-[10px] bg-slate-800 px-5 text-sm font-medium text-white hover:bg-slate-700">Cargar mercancía</button>
    </form>

    <?php if($cliente): ?>
        <script>
            /* CUS-013 · carrito de la orden de salida. Cantidades en milésimas (enteros), igual que App\Support\Milesimas. */
            function ordenSalida(cfg) {
                return {
                    bls: cfg.bls,
                    hoy: cfg.hoy,
                    items: [],
                    abiertos: {},
                    cantidades: {},
                    elegidos: {},
                    verSeriales: {},
                    escaneo: '',
                    aviso: null,
                    destinatario: cfg.anterior.destinatario,
                    fecha: cfg.anterior.fecha,
                    enviando: false,
                    mapaLineas: {},
                    mapaBultos: {},
                    mapaBultosId: {},
                    mapaSeriales: {},
                    audio: null,

                    init() {
                        for (const bl of this.bls) {
                            this.abiertos[bl.id] = false;
                            for (const b of bl.bultos) {
                                b.bl = bl;
                                this.mapaBultos[b.codigo] = b;
                                this.mapaBultosId[b.id] = b;
                                for (const l of b.lineas) {
                                    l.bulto = b;
                                    this.mapaLineas[l.id] = l;
                                    this.cantidades[l.id] = '';
                                    this.elegidos[l.id] = [];
                                    this.verSeriales[l.id] = false;
                                    for (const s of l.seriales) this.mapaSeriales[s.codigo] = { id: s.id, linea: l };
                                }
                            }
                        }
                        if (this.bls.length) this.abiertos[this.bls[0].id] = true;

                        const guardado = this.leer();
                        if (guardado) {
                            this.items = this.depurar(guardado.items || []);
                            if (!this.destinatario && guardado.destinatario) this.destinatario = guardado.destinatario;
                            if (!this.fecha && guardado.fecha) this.fecha = guardado.fecha;
                        }

                        this.$watch('items', () => this.guardar());
                        this.$watch('destinatario', () => this.guardar());
                        this.$watch('fecha', () => this.guardar());
                        this.$nextTick(() => this.$refs.escaner && this.$refs.escaner.focus());
                    },

                    // ---------- almacenamiento local (O7) ----------
                    clave() { return 'kosmos.salida.cliente.' + cfg.clienteId; },
                    leer() { try { return JSON.parse(localStorage.getItem(this.clave()) || 'null'); } catch (e) { return null; } },
                    guardar() { try { localStorage.setItem(this.clave(), JSON.stringify({ items: this.items, destinatario: this.destinatario, fecha: this.fecha })); } catch (e) {} },
                    vaciar() { this.items = []; this.aviso = null; try { localStorage.removeItem(this.clave()); } catch (e) {} },
                    /** Quita del carrito guardado lo que ya no está disponible (otro usuario lo reservó o despachó). */
                    depurar(items) {
                        const vivos = items.filter(i => {
                            if (i.tipo === 'COMPLETO') { const b = this.mapaBultosId[i.bulto_id]; return !!(b && b.completo); }
                            const l = this.mapaLineas[i.linea_id];
                            if (!l) return false;
                            if (i.tipo === 'SERIAL') {
                                const ids = new Set(l.seriales.map(s => s.id));
                                i.seriales = (i.seriales || []).filter(id => ids.has(id));
                                return i.seriales.length > 0;
                            }
                            return !l.serializado && this.mil(i.cantidad) > 0;
                        });
                        this.items = vivos;
                        return vivos.filter(i => {
                            const lineas = i.tipo === 'COMPLETO' ? this.mapaBultosId[i.bulto_id].lineas : [this.mapaLineas[i.linea_id]];
                            return lineas.every(l => this.usado(l) <= this.mil(l.disponible));
                        });
                    },

                    // ---------- cantidades ----------
                    mil(t) {
                        const s = String(t ?? '').trim().replace(',', '.');
                        if (!/^\d+(\.\d{1,3})?$/.test(s)) return null;
                        const [e, d = ''] = s.split('.');
                        return parseInt(e, 10) * 1000 + parseInt((d + '000').slice(0, 3), 10);
                    },
                    txt(m) { return Math.floor(m / 1000) + '.' + String(m % 1000).padStart(3, '0'); },
                    usado(l) {
                        let m = 0;
                        for (const i of this.items) {
                            if (i.tipo === 'COMPLETO' && i.bulto_id === l.bulto_id) m += this.mil(l.disponible);
                            if (i.tipo === 'PARCIAL' && i.linea_id === l.id) m += this.mil(i.cantidad);
                            if (i.tipo === 'SERIAL' && i.linea_id === l.id) m += i.seriales.length * 1000;
                        }
                        return m;
                    },
                    libre(l) { return this.mil(l.disponible) - this.usado(l); },
                    bultoEnCarrito(b) { return this.items.some(i => i.tipo === 'COMPLETO' && i.bulto_id === b.id); },
                    bultoTocado(b) { return b.lineas.some(l => this.usado(l) > 0); },
                    serialEnCarrito(id) { return this.items.some(i => i.tipo === 'SERIAL' && i.seriales.includes(id)); },
                    serialesLibres(l) { return l.seriales.filter(s => !this.serialEnCarrito(s.id)); },

                    // ---------- avisos y beep ----------
                    error(texto) { this.aviso = { tipo: 'error', texto }; this.beep(true); },
                    ok(texto) { this.aviso = { tipo: 'ok', texto }; this.beep(false); },
                    beep(esError) {
                        try {
                            this.audio = this.audio || new (window.AudioContext || window.webkitAudioContext)();
                            const osc = this.audio.createOscillator();
                            const vol = this.audio.createGain();
                            osc.type = esError ? 'square' : 'sine';
                            osc.frequency.value = esError ? 220 : 880;
                            vol.gain.value = 0.08;
                            osc.connect(vol).connect(this.audio.destination);
                            osc.start();
                            osc.stop(this.audio.currentTime + (esError ? 0.35 : 0.12));
                        } catch (e) {}
                    },

                    // ---------- COMPLETO (O4) ----------
                    agregarCompleto(b, silencioso) {
                        if (!b.completo) return silencioso ? false : this.error(b.codigo + ': el bulto no sale completo (tiene unidades en cuarentena, reservadas o despachadas). Use cantidad o seriales.');
                        if (this.bultoEnCarrito(b)) return silencioso ? false : this.error(b.codigo + ' ya está completo en el carrito.');
                        if (this.bultoTocado(b)) return silencioso ? false : this.error(b.codigo + ': ya hay unidades de este bulto en el carrito. Quítelas para sacarlo completo.');
                        this.items.push({ tipo: 'COMPLETO', bulto_id: b.id });
                        if (!silencioso) this.ok(b.codigo + ' agregado completo.');
                        return true;
                    },

                    // ---------- PARCIAL y SERIAL (O5): una fila por línea ----------
                    sumarCantidad(l, m) {
                        const item = this.items.find(i => i.tipo === 'PARCIAL' && i.linea_id === l.id);
                        if (item) item.cantidad = this.txt(this.mil(item.cantidad) + m); else this.items.push({ tipo: 'PARCIAL', linea_id: l.id, cantidad: this.txt(m) });
                    },
                    sumarSeriales(l, ids) {
                        const item = this.items.find(i => i.tipo === 'SERIAL' && i.linea_id === l.id);
                        if (item) item.seriales.push(...ids); else this.items.push({ tipo: 'SERIAL', linea_id: l.id, seriales: ids });
                    },
                    agregarCantidad(l) {
                        if (l.serializado) return this.error('La línea tiene seriales: elija los seriales o saque el bulto completo.');
                        if (this.bultoEnCarrito(l.bulto)) return this.error(l.bulto.codigo + ' ya está completo en el carrito.');
                        const m = this.mil(this.cantidades[l.id]);
                        if (!m) return this.error('Escriba una cantidad mayor que cero, con máximo 3 decimales.');
                        if (l.unidad === 'UND' && m % 1000 !== 0) return this.error('El producto se maneja en unidades (UND): la cantidad debe ser entera.');
                        if (m > this.libre(l)) return this.error('La cantidad supera lo disponible legalizado. Saldo: ' + this.txt(this.libre(l)) + ' ' + l.unidad + ' (EX-01).');
                        this.sumarCantidad(l, m);
                        this.cantidades[l.id] = '';
                        this.ok(this.txt(m) + ' ' + l.unidad + ' de ' + l.sku + ' (' + l.bulto.codigo + ') agregadas.');
                    },
                    agregarSeriales(l, ids) {
                        if (!l.serializado) return this.error('La línea no tiene seriales: agréguela por cantidad.');
                        if (this.bultoEnCarrito(l.bulto)) return this.error(l.bulto.codigo + ' ya está completo en el carrito.');
                        const nuevos = ids.filter(id => !this.serialEnCarrito(id));
                        if (nuevos.length === 0) return this.error('Elija seriales que no estén en el carrito.');
                        if (nuevos.length * 1000 > this.libre(l)) return this.error('Los seriales superan lo disponible de la línea (EX-01).');
                        this.sumarSeriales(l, nuevos);
                        this.elegidos[l.id] = [];
                        this.ok(nuevos.length + ' serial(es) de ' + l.sku + ' agregado(s).');
                    },

                    // ---------- "Agregar todo el BL" (O6): COMPLETO si se puede; si no, lo disponible por línea ----------
                    agregarBl(bl) {
                        let agregados = 0;
                        for (const b of bl.bultos) {
                            if (this.bultoEnCarrito(b)) continue;
                            if (b.completo && !this.bultoTocado(b) && this.agregarCompleto(b, true)) { agregados++; continue; }
                            for (const l of b.lineas) {
                                const libre = this.libre(l);
                                if (libre <= 0) continue;
                                if (l.serializado) {
                                    const ids = this.serialesLibres(l).slice(0, Math.floor(libre / 1000)).map(s => s.id);
                                    if (ids.length) { this.sumarSeriales(l, ids); agregados++; }
                                } else {
                                    this.sumarCantidad(l, libre);
                                    agregados++;
                                }
                            }
                        }
                        if (agregados === 0) return this.error('Todo lo disponible del BL ' + bl.numero_bl + ' ya está en el carrito.');
                        this.ok('BL ' + bl.numero_bl + ': ' + agregados + ' ítem(s) agregados al carrito.');
                    },

                    // ---------- lector USB (modo teclado: código + Enter) ----------
                    escanear() {
                        const codigo = this.escaneo.trim().toUpperCase();
                        this.escaneo = '';
                        if (!codigo) return;
                        const b = this.mapaBultos[codigo];
                        if (b) { this.abiertos[b.bl.id] = true; return this.agregarCompleto(b); }
                        const s = this.mapaSeriales[codigo];
                        if (s) {
                            this.abiertos[s.linea.bulto.bl.id] = true;
                            if (this.serialEnCarrito(s.id)) return this.error('El serial ' + codigo + ' ya está en el carrito.');
                            return this.agregarSeriales(s.linea, [s.id]);
                        }
                        this.error('El código ' + codigo + ' no está disponible para despachar de este cliente.');
                    },

                    // ---------- carrito ----------
                    quitar(indice) { this.items.splice(indice, 1); this.aviso = null; },
                    titulo(i) {
                        if (i.tipo === 'COMPLETO') { const b = this.mapaBultosId[i.bulto_id]; return b ? b.codigo + ' · bulto completo' : '—'; }
                        const l = this.mapaLineas[i.linea_id];
                        return l ? l.bulto.codigo + ' · ' + l.sku : '—';
                    },
                    detalle(i) {
                        if (i.tipo === 'COMPLETO') {
                            const b = this.mapaBultosId[i.bulto_id];
                            return b ? 'BL ' + b.bl.numero_bl + ' · ' + b.lineas.map(l => l.sku + ' ' + l.disponible + ' ' + l.unidad).join(' · ') : '';
                        }
                        const l = this.mapaLineas[i.linea_id];
                        if (!l) return '';
                        return 'BL ' + l.bulto.bl.numero_bl + ' · ' + (i.tipo === 'PARCIAL' ? i.cantidad + ' ' + l.unidad : i.seriales.length + ' serial(es)');
                    },
                    get totales() {
                        const t = {};
                        for (const l of Object.values(this.mapaLineas)) {
                            const m = this.usado(l);
                            if (m > 0) t[l.unidad] = (t[l.unidad] || 0) + m;
                        }
                        return Object.entries(t).map(([u, m]) => this.txt(m) + ' ' + u).join(' · ');
                    },
                    get carrito() {
                        return JSON.stringify(this.items.map(i => i.tipo === 'COMPLETO'
                            ? { tipo: 'COMPLETO', bulto_id: i.bulto_id }
                            : (i.tipo === 'PARCIAL' ? { tipo: 'PARCIAL', linea_id: i.linea_id, cantidad: i.cantidad } : { tipo: 'SERIAL', linea_id: i.linea_id, seriales: i.seriales })));
                    },
                    get listo() { return this.items.length > 0 && this.destinatario.trim() !== '' && !!this.fecha && this.fecha >= this.hoy; },
                    enviar(evento) {
                        if (this.enviando || !this.listo) {
                            evento.preventDefault();
                            if (!this.enviando) this.error('Agregue mercancía al carrito y complete el destinatario y la fecha estimada (desde hoy).');
                            return;
                        }
                        this.enviando = true;
                    },
                };
            }
        </script>

        <form method="POST" action="<?php echo e(route('ordenes-salida.store')); ?>"
              x-data="ordenSalida(<?php echo e(Js::from($config)); ?>)" @submit="enviar($event)" class="flex flex-col gap-5">
            <?php echo csrf_field(); ?>
            <input type="hidden" name="cliente_id" value="<?php echo e($cliente->id); ?>">
            <input type="hidden" name="carrito" :value="carrito">

            <div x-show="aviso" x-cloak role="status"
                 :class="aviso && aviso.tipo === 'error' ? 'border-red-200 bg-red-50 text-red-800' : 'border-green-200 bg-green-50 text-green-800'"
                 class="flex items-start gap-2.5 rounded-xl border px-4 py-3 text-sm">
                <span class="flex-1" x-text="aviso ? aviso.texto : ''"></span>
                <button type="button" @click="aviso = null" aria-label="Cerrar aviso"><?php if (isset($component)) { $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6 = $component; } ?>
<?php if (isset($attributes)) { $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6 = $attributes; } ?>
<?php $component = Illuminate\View\AnonymousComponent::resolve(['view' => 'components.icono','data' => ['nombre' => 'cerrar','class' => 'size-4']] + (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag ? $attributes->all() : [])); ?>
<?php $component->withName('icono'); ?>
<?php if ($component->shouldRender()): ?>
<?php $__env->startComponent($component->resolveView(), $component->data()); ?>
<?php if (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag): ?>
<?php $attributes = $attributes->except(\Illuminate\View\AnonymousComponent::ignoredParameterNames()); ?>
<?php endif; ?>
<?php $component->withAttributes(['nombre' => 'cerrar','class' => 'size-4']); ?>
<?php echo $__env->renderComponent(); ?>
<?php endif; ?>
<?php if (isset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $attributes = $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?>
<?php if (isset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $component = $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?></button>
            </div>

            <?php if($errorCarrito): ?>
                <p class="rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-800"><?php echo e($errorCarrito); ?></p>
            <?php endif; ?>

            <div class="grid items-start gap-5 xl:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]">
                
                <div class="flex flex-col gap-4">
                    <div class="rounded-[14px] border border-slate-200 bg-white p-5">
                        <label for="escaner" class="text-sm font-medium">Lector de códigos</label>
                        <p class="text-xs text-slate-500">Escanee un bulto (BUL-…) para sacarlo completo o un serial para sacarlo por unidad. También puede escribir el código y pulsar Enter.</p>
                        <input id="escaner" x-ref="escaner" x-model="escaneo" @keydown.enter.prevent="escanear()" autocomplete="off"
                               class="mt-2 h-[46px] w-full max-w-md rounded-[10px] border border-slate-300 px-3 font-mono text-[15px] uppercase" placeholder="BUL-251126-0001 o ACME-00001-0001">
                    </div>

                    <p class="text-xs text-slate-500">
                        Los BL están ordenados por fecha de ingreso. <span class="rounded-full border border-acento-300 px-2 py-0.5 font-medium text-acento-800">FIFO</span>
                        marca el BL más antiguo de cada producto: es una sugerencia, no una obligación (O12).
                    </p>

                    <template x-for="bl in bls" :key="bl.id">
                        <section class="rounded-[14px] border border-slate-200 bg-white">
                            <div class="flex flex-wrap items-center gap-3 px-5 py-3.5">
                                <button type="button" @click="abiertos[bl.id] = !abiertos[bl.id]" :aria-expanded="abiertos[bl.id]"
                                        class="flex min-w-0 flex-1 flex-wrap items-center gap-x-3 gap-y-1 text-left">
                                    <span class="text-slate-400" x-text="abiertos[bl.id] ? '▾' : '▸'" aria-hidden="true"></span>
                                    <span class="font-mono text-[15px] font-semibold" x-text="bl.numero_bl"></span>
                                    <span class="text-xs text-slate-500">Ingreso <span x-text="bl.fecha_ingreso"></span> · <span x-text="bl.dias"></span> días en bodega · <span x-text="bl.bultos.length"></span> bultos</span>
                                    <span x-show="bl.fifo" class="rounded-full border border-acento-300 px-2 py-0.5 text-xs font-medium text-acento-800">FIFO · más antiguo</span>
                                </button>
                                <button type="button" @click="agregarBl(bl)"
                                        class="h-9 rounded-[10px] border border-slate-300 px-3 text-sm font-medium hover:bg-slate-50">Agregar todo el BL</button>
                            </div>

                            <div x-show="abiertos[bl.id]" class="overflow-x-auto border-t border-slate-200">
                                <table class="w-full min-w-[720px] text-sm">
                                    <thead>
                                        <tr class="text-left text-xs uppercase tracking-wide text-slate-500">
                                            <th scope="col" class="px-4 py-3 font-semibold">Bulto</th>
                                            <th scope="col" class="px-4 py-3 font-semibold">Pallet · Bodega · Ubicación</th>
                                            <th scope="col" class="px-4 py-3 font-semibold">Líneas disponibles</th>
                                            <th scope="col" class="px-4 py-3"><span class="sr-only">Bulto completo</span></th>
                                        </tr>
                                    </thead>
                                    <tbody>
                                        <template x-for="b in bl.bultos" :key="b.id">
                                            <tr class="border-t border-slate-100 align-top">
                                                <td class="px-4 py-3 font-mono text-[13px] font-semibold" x-text="b.codigo"></td>
                                                <td class="px-4 py-3 font-mono text-[13px]">
                                                    <span x-text="b.pallet"></span> · <span x-text="b.bodega || '—'"></span><span x-show="b.lugar" x-text="' · ' + b.lugar"></span>
                                                </td>
                                                <td class="px-4 py-3">
                                                    <div class="flex flex-col gap-3">
                                                        <template x-for="l in b.lineas" :key="l.id">
                                                            <div class="flex flex-col gap-2">
                                                                <div class="flex flex-wrap items-center gap-x-2 gap-y-1">
                                                                    <span class="font-mono text-[13px]" x-text="l.sku"></span>
                                                                    <span class="text-xs text-slate-500" x-text="l.descripcion"></span>
                                                                    <span x-show="l.fifo" class="rounded-full border border-acento-300 px-1.5 text-[11px] font-medium text-acento-800">FIFO</span>
                                                                </div>
                                                                <p class="text-xs tabular-nums text-slate-600">
                                                                    Disponible <strong x-text="l.disponible"></strong> <span x-text="l.unidad"></span>
                                                                    · libre para agregar <strong x-text="txt(libre(l))"></strong>
                                                                    <span x-show="l.serializado" class="text-marca-600" x-text="'· ' + l.seriales.length + ' seriales'"></span>
                                                                </p>

                                                                <div x-show="!l.serializado" class="flex flex-wrap items-center gap-2">
                                                                    <label :for="'cantidad-' + l.id" class="sr-only">Cantidad</label>
                                                                    <input :id="'cantidad-' + l.id" x-model="cantidades[l.id]" inputmode="decimal" @keydown.enter.prevent="agregarCantidad(l)"
                                                                           :disabled="bultoEnCarrito(b) || libre(l) <= 0"
                                                                           class="h-9 w-32 rounded-[10px] border border-slate-300 px-2.5 text-right text-sm tabular-nums disabled:bg-slate-50" placeholder="0">
                                                                    <button type="button" @click="agregarCantidad(l)" :disabled="bultoEnCarrito(b) || libre(l) <= 0"
                                                                            class="h-9 rounded-[10px] bg-slate-800 px-3 text-sm font-medium text-white hover:bg-slate-700 disabled:opacity-40">Agregar</button>
                                                                </div>

                                                                <div x-show="l.serializado" class="flex flex-col gap-2">
                                                                    <button type="button" @click="verSeriales[l.id] = !verSeriales[l.id]" :disabled="bultoEnCarrito(b)"
                                                                            class="self-start text-sm text-marca-600 hover:underline disabled:opacity-40"
                                                                            x-text="verSeriales[l.id] ? 'Ocultar seriales' : 'Elegir seriales'"></button>
                                                                    <div x-show="verSeriales[l.id]" class="flex flex-col gap-2">
                                                                        <div class="flex flex-wrap items-center gap-3">
                                                                            <button type="button" class="text-xs text-marca-600 hover:underline"
                                                                                    @click="elegidos[l.id] = serialesLibres(l).map(s => s.id)">Elegir todos</button>
                                                                            <span class="text-xs text-slate-500"><span x-text="elegidos[l.id].length"></span> elegidos</span>
                                                                        </div>
                                                                        <div class="grid max-h-56 grid-cols-[repeat(auto-fill,minmax(180px,1fr))] gap-1.5 overflow-y-auto rounded-[10px] border border-slate-200 p-2.5">
                                                                            <template x-for="s in l.seriales" :key="s.id">
                                                                                <label class="flex items-center gap-2 font-mono text-[12px]" :class="serialEnCarrito(s.id) ? 'text-slate-400' : ''">
                                                                                    <input type="checkbox" :value="s.id" x-model.number="elegidos[l.id]" :disabled="serialEnCarrito(s.id)" class="rounded border-slate-300">
                                                                                    <span x-text="s.codigo"></span>
                                                                                </label>
                                                                            </template>
                                                                        </div>
                                                                        <button type="button" @click="agregarSeriales(l, elegidos[l.id])" :disabled="elegidos[l.id].length === 0"
                                                                                class="h-9 self-start rounded-[10px] bg-slate-800 px-3 text-sm font-medium text-white hover:bg-slate-700 disabled:opacity-40">Agregar seriales</button>
                                                                    </div>
                                                                </div>
                                                            </div>
                                                        </template>
                                                    </div>
                                                </td>
                                                <td class="px-4 py-3 text-right">
                                                    <button type="button" @click="agregarCompleto(b)" :disabled="!b.completo || bultoEnCarrito(b) || bultoTocado(b)"
                                                            :title="b.completo ? 'Sacar el bulto entero' : 'Solo sale completo un bulto 100 % legalizado y sin reservas ni despachos'"
                                                            class="h-9 rounded-[10px] border border-slate-300 px-3 text-sm font-medium hover:bg-slate-50 disabled:opacity-40"
                                                            x-text="bultoEnCarrito(b) ? 'En el carrito' : 'Completo'"></button>
                                                </td>
                                            </tr>
                                        </template>
                                    </tbody>
                                </table>
                            </div>
                        </section>
                    </template>

                    <p x-show="bls.length === 0" class="rounded-[14px] border border-slate-200 bg-white p-8 text-center text-sm text-slate-500">El cliente no tiene mercancía legalizada disponible para despachar (EX-04).</p>
                </div>

                
                <div class="flex flex-col gap-4 xl:sticky xl:top-4">
                    <div class="flex flex-col rounded-[14px] border border-slate-200 bg-white">
                        <div class="flex items-center justify-between gap-3 border-b border-slate-200 px-5 py-4">
                            <div>
                                <h2 class="text-[15px] font-semibold">Carrito</h2>
                                <p class="text-xs text-slate-500"><span x-text="items.length"></span> ítems · se guarda en este navegador</p>
                            </div>
                            <button type="button" x-show="items.length" @click="vaciar()" class="text-sm text-red-700 hover:underline">Vaciar</button>
                        </div>
                        <ul class="max-h-[420px] divide-y divide-slate-100 overflow-y-auto">
                            <template x-for="(item, indice) in items" :key="indice">
                                <li class="flex items-start gap-3 px-5 py-3 text-sm">
                                    <span class="mt-0.5 shrink-0 rounded-full bg-marca-50 px-2 py-0.5 text-[11px] font-semibold text-marca-900" x-text="item.tipo"></span>
                                    <div class="min-w-0 flex-1">
                                        <p class="font-mono text-[13px] font-semibold" x-text="titulo(item)"></p>
                                        <p class="text-xs text-slate-500" x-text="detalle(item)"></p>
                                    </div>
                                    <button type="button" @click="quitar(indice)" class="text-slate-400 hover:text-red-700" aria-label="Quitar del carrito"><?php if (isset($component)) { $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6 = $component; } ?>
<?php if (isset($attributes)) { $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6 = $attributes; } ?>
<?php $component = Illuminate\View\AnonymousComponent::resolve(['view' => 'components.icono','data' => ['nombre' => 'cerrar','class' => 'size-4']] + (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag ? $attributes->all() : [])); ?>
<?php $component->withName('icono'); ?>
<?php if ($component->shouldRender()): ?>
<?php $__env->startComponent($component->resolveView(), $component->data()); ?>
<?php if (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag): ?>
<?php $attributes = $attributes->except(\Illuminate\View\AnonymousComponent::ignoredParameterNames()); ?>
<?php endif; ?>
<?php $component->withAttributes(['nombre' => 'cerrar','class' => 'size-4']); ?>
<?php echo $__env->renderComponent(); ?>
<?php endif; ?>
<?php if (isset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $attributes = $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?>
<?php if (isset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $component = $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?></button>
                                </li>
                            </template>
                        </ul>
                        <p x-show="items.length === 0" class="px-5 py-8 text-center text-sm text-slate-500">El carrito está vacío.</p>
                        <p x-show="items.length" class="border-t border-slate-200 px-5 py-3 text-sm">Total: <strong class="tabular-nums" x-text="totales"></strong></p>
                    </div>

                    <div class="flex flex-col gap-4 rounded-[14px] border border-slate-200 bg-white p-5">
                        <div class="flex flex-col gap-1.5">
                            <label for="destinatario" class="text-sm font-medium">Destinatario</label>
                            <input id="destinatario" name="destinatario" x-model="destinatario" maxlength="255" required
                                   class="h-[46px] rounded-[10px] border border-slate-300 px-3 text-[15px]" placeholder="Quién recibe la mercancía">
                            <?php $__errorArgs = ['destinatario'];
$__bag = $errors->getBag($__errorArgs[1] ?? 'default');
if ($__bag->has($__errorArgs[0])) :
if (isset($message)) { $__messageOriginal = $message; }
$message = $__bag->first($__errorArgs[0]); ?> <p class="text-sm text-red-700"><?php echo e($message); ?></p> <?php unset($message);
if (isset($__messageOriginal)) { $message = $__messageOriginal; }
endif;
unset($__errorArgs, $__bag); ?>
                        </div>
                        <div class="flex flex-col gap-1.5">
                            <label for="fecha_estimada" class="text-sm font-medium">Fecha estimada de salida</label>
                            <input id="fecha_estimada" name="fecha_estimada" type="date" x-model="fecha" :min="hoy" required
                                   class="h-[46px] rounded-[10px] border border-slate-300 px-3 text-[15px]">
                            <?php $__errorArgs = ['fecha_estimada'];
$__bag = $errors->getBag($__errorArgs[1] ?? 'default');
if ($__bag->has($__errorArgs[0])) :
if (isset($message)) { $__messageOriginal = $message; }
$message = $__bag->first($__errorArgs[0]); ?> <p class="text-sm text-red-700"><?php echo e($message); ?></p> <?php unset($message);
if (isset($__messageOriginal)) { $message = $__messageOriginal; }
endif;
unset($__errorArgs, $__bag); ?>
                        </div>
                        <div class="flex items-start gap-2.5 rounded-[10px] border border-yellow-200 bg-yellow-50 p-3 text-sm text-yellow-900">
                            <?php if (isset($component)) { $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6 = $component; } ?>
<?php if (isset($attributes)) { $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6 = $attributes; } ?>
<?php $component = Illuminate\View\AnonymousComponent::resolve(['view' => 'components.icono','data' => ['nombre' => 'alerta','class' => 'mt-0.5 size-[18px]']] + (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag ? $attributes->all() : [])); ?>
<?php $component->withName('icono'); ?>
<?php if ($component->shouldRender()): ?>
<?php $__env->startComponent($component->resolveView(), $component->data()); ?>
<?php if (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag): ?>
<?php $attributes = $attributes->except(\Illuminate\View\AnonymousComponent::ignoredParameterNames()); ?>
<?php endif; ?>
<?php $component->withAttributes(['nombre' => 'alerta','class' => 'mt-0.5 size-[18px]']); ?>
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
                            <span>La orden <strong>no se edita</strong>. Mientras nadie empiece el picking se puede anular y crear otra.</span>
                        </div>
                        <button type="submit" :disabled="enviando || !listo"
                                class="inline-flex h-11 items-center justify-center gap-2 rounded-[10px] bg-marca-600 px-5 text-sm font-semibold text-white hover:bg-marca-700 disabled:opacity-50">
                            <?php if (isset($component)) { $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6 = $component; } ?>
<?php if (isset($attributes)) { $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6 = $attributes; } ?>
<?php $component = Illuminate\View\AnonymousComponent::resolve(['view' => 'components.icono','data' => ['nombre' => 'check','class' => 'size-[18px]']] + (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag ? $attributes->all() : [])); ?>
<?php $component->withName('icono'); ?>
<?php if ($component->shouldRender()): ?>
<?php $__env->startComponent($component->resolveView(), $component->data()); ?>
<?php if (isset($attributes) && $attributes instanceof Illuminate\View\ComponentAttributeBag): ?>
<?php $attributes = $attributes->except(\Illuminate\View\AnonymousComponent::ignoredParameterNames()); ?>
<?php endif; ?>
<?php $component->withAttributes(['nombre' => 'check','class' => 'size-[18px]']); ?>
<?php echo $__env->renderComponent(); ?>
<?php endif; ?>
<?php if (isset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $attributes = $__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__attributesOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?>
<?php if (isset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6)): ?>
<?php $component = $__componentOriginal1cc77f99ef34ed73061e695fbeb001f6; ?>
<?php unset($__componentOriginal1cc77f99ef34ed73061e695fbeb001f6); ?>
<?php endif; ?> <span x-text="enviando ? 'Generando…' : 'Generar orden de salida'"></span>
                        </button>
                    </div>
                </div>
            </div>
        </form>
    <?php endif; ?>
<?php $__env->stopSection(); ?>

<?php echo $__env->make('layouts.app', array_diff_key(get_defined_vars(), ['__data' => 1, '__path' => 1]))->render(); ?><?php /**PATH E:\Kosmos\resources\views/ordenes-salida/create.blade.php ENDPATH**/ ?>