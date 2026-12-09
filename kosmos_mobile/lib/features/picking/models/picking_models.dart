class OrdenCliente {
  const OrdenCliente({
    required this.codigoCorto,
    required this.razonSocial,
  });

  final String codigoCorto;
  final String razonSocial;

  factory OrdenCliente.fromJson(Map<String, dynamic> json) {
    return OrdenCliente(
      codigoCorto: (json['codigo_corto'] ?? '').toString(),
      razonSocial: (json['razon_social'] ?? '').toString(),
    );
  }
}

class OrdenOperario {
  const OrdenOperario({
    required this.id,
    required this.nombre,
  });

  final int id;
  final String nombre;

  factory OrdenOperario.fromJson(Map<String, dynamic> json) {
    return OrdenOperario(
      id: (json['id'] as num).toInt(),
      nombre: (json['nombre'] ?? '').toString(),
    );
  }
}

class OrdenAvance {
  const OrdenAvance({
    required this.lineasTotal,
    required this.lineasCompletas,
    this.lineasCortas,
    required this.puedeFinalizar,
  });

  final int lineasTotal;
  final int lineasCompletas;
  final int? lineasCortas;
  final bool puedeFinalizar;

  factory OrdenAvance.fromJson(Map<String, dynamic> json) {
    return OrdenAvance(
      lineasTotal: (json['lineas_total'] as num?)?.toInt() ?? 0,
      lineasCompletas: (json['lineas_completas'] as num?)?.toInt() ?? 0,
      lineasCortas: (json['lineas_cortas'] as num?)?.toInt(),
      puedeFinalizar: json['puede_finalizar'] == true,
    );
  }
}

class OrdenSerial {
  const OrdenSerial({
    required this.codigo,
    required this.confirmado,
  });

  final String codigo;
  final bool confirmado;

  factory OrdenSerial.fromJson(Map<String, dynamic> json) {
    return OrdenSerial(
      codigo: (json['codigo'] ?? '').toString(),
      confirmado: json['confirmado'] == true,
    );
  }
}

class OrdenLinea {
  const OrdenLinea({
    required this.id,
    required this.tipo,
    required this.bulto,
    this.pallet,
    this.bodega,
    this.ubicacion,
    required this.sku,
    required this.descripcion,
    required this.unidad,
    required this.solicitada,
    required this.confirmada,
    required this.pendiente,
    required this.completa,
    required this.corta,
    this.cantidadSugerida,
    this.seriales,
    this.serialesTotal,
  });

  final int id;
  final String tipo; // COMPLETO | PARCIAL | SERIAL
  final String bulto;
  final String? pallet;
  final String? bodega;
  final String? ubicacion;
  final String sku;
  final String descripcion;
  final String unidad;
  final String solicitada;
  final String confirmada;
  final String pendiente;
  final bool completa;
  final bool corta;
  final String? cantidadSugerida;
  final List<OrdenSerial>? seriales;
  final int? serialesTotal;

  bool get esCompleto => tipo == 'COMPLETO';
  bool get esParcial => tipo == 'PARCIAL';
  bool get esSerial => tipo == 'SERIAL';
  bool get esEntero => unidad.toUpperCase() == 'UND';

  factory OrdenLinea.fromJson(Map<String, dynamic> json) {
    return OrdenLinea(
      id: (json['id'] as num).toInt(),
      tipo: (json['tipo'] ?? '').toString(),
      bulto: (json['bulto'] ?? '').toString(),
      pallet: json['pallet']?.toString(),
      bodega: json['bodega']?.toString(),
      ubicacion: json['ubicacion']?.toString(),
      sku: (json['sku'] ?? '').toString(),
      descripcion: (json['descripcion'] ?? '').toString(),
      unidad: (json['unidad'] ?? 'UND').toString(),
      solicitada: (json['solicitada'] ?? '0').toString(),
      confirmada: (json['confirmada'] ?? '0').toString(),
      pendiente: (json['pendiente'] ?? '0').toString(),
      completa: json['completa'] == true,
      corta: json['corta'] == true,
      cantidadSugerida: json['cantidad_sugerida']?.toString(),
      seriales: json['seriales'] is List
          ? (json['seriales'] as List)
              .whereType<Map>()
              .map((e) => OrdenSerial.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : null,
      serialesTotal: (json['seriales_total'] as num?)?.toInt(),
    );
  }
}

class OrdenBlTarjeta {
  const OrdenBlTarjeta({
    required this.blId,
    required this.numeroBl,
    required this.lineasTotal,
    required this.lineasCompletas,
    required this.lineas,
  });

  final int blId;
  final String numeroBl;
  final int lineasTotal;
  final int lineasCompletas;
  final List<OrdenLinea> lineas;

  factory OrdenBlTarjeta.fromJson(Map<String, dynamic> json) {
    return OrdenBlTarjeta(
      blId: (json['bl_id'] as num).toInt(),
      numeroBl: (json['numero_bl'] ?? '').toString(),
      lineasTotal: (json['lineas_total'] as num?)?.toInt() ?? 0,
      lineasCompletas: (json['lineas_completas'] as num?)?.toInt() ?? 0,
      lineas: ((json['lineas'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => OrdenLinea.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }

  OrdenBlTarjeta copyWith({List<OrdenLinea>? lineas}) {
    final nextLineas = lineas ?? this.lineas;
    return OrdenBlTarjeta(
      blId: blId,
      numeroBl: numeroBl,
      lineasTotal: nextLineas.length,
      lineasCompletas: nextLineas.where((l) => l.completa).length,
      lineas: nextLineas,
    );
  }
}

class OrdenSalida {
  const OrdenSalida({
    required this.id,
    required this.consecutivo,
    required this.estado,
    required this.estadoEtiqueta,
    required this.cliente,
    required this.destinatario,
    this.fechaEstimada,
    this.operario,
    this.tomadaAt,
    this.despachadoAt,
    required this.notaDisponible,
    required this.avance,
    this.bls,
  });

  final int id;
  final String consecutivo;
  final String estado;
  final String estadoEtiqueta;
  final OrdenCliente cliente;
  final String destinatario;
  final String? fechaEstimada;
  final OrdenOperario? operario;
  final String? tomadaAt;
  final String? despachadoAt;
  final bool notaDisponible;
  final OrdenAvance avance;
  final List<OrdenBlTarjeta>? bls;

  bool get estaPendiente => estado == 'PENDIENTE_PICKING';
  bool get estaEnPicking => estado == 'EN_PICKING';
  bool get estaDespachada =>
      estado == 'DESPACHADO' || estado == 'DESPACHADO_PARCIAL';

  factory OrdenSalida.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    return OrdenSalida(
      id: (data['id'] as num).toInt(),
      consecutivo: (data['consecutivo'] ?? '').toString(),
      estado: (data['estado'] ?? '').toString(),
      estadoEtiqueta: (data['estado_etiqueta'] ?? '').toString(),
      cliente: OrdenCliente.fromJson(
        Map<String, dynamic>.from((data['cliente'] as Map?) ?? const {}),
      ),
      destinatario: (data['destinatario'] ?? '').toString(),
      fechaEstimada: data['fecha_estimada']?.toString(),
      operario: data['operario'] is Map
          ? OrdenOperario.fromJson(
              Map<String, dynamic>.from(data['operario'] as Map),
            )
          : null,
      tomadaAt: data['tomada_at']?.toString(),
      despachadoAt: data['despachado_at']?.toString(),
      notaDisponible: data['nota_disponible'] == true,
      avance: OrdenAvance.fromJson(
        Map<String, dynamic>.from((data['avance'] as Map?) ?? const {}),
      ),
      bls: data['bls'] is List
          ? (data['bls'] as List)
              .whereType<Map>()
              .map(
                (e) => OrdenBlTarjeta.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
          : null,
    );
  }

  OrdenSalida copyWith({
    OrdenAvance? avance,
    List<OrdenBlTarjeta>? bls,
  }) {
    return OrdenSalida(
      id: id,
      consecutivo: consecutivo,
      estado: estado,
      estadoEtiqueta: estadoEtiqueta,
      cliente: cliente,
      destinatario: destinatario,
      fechaEstimada: fechaEstimada,
      operario: operario,
      tomadaAt: tomadaAt,
      despachadoAt: despachadoAt,
      notaDisponible: notaDisponible,
      avance: avance ?? this.avance,
      bls: bls ?? this.bls,
    );
  }
}

class EscaneoPickingResultado {
  const EscaneoPickingResultado({
    required this.resultado,
    required this.tipo,
    required this.codigo,
    required this.mensaje,
    required this.lineas,
    required this.avance,
  });

  final String resultado; // CONFIRMADO | SELECCIONAR
  final String tipo; // PALLET | BULTO | SERIAL
  final String codigo;
  final String mensaje;
  final List<OrdenLinea> lineas;
  final OrdenAvance avance;

  bool get esSeleccionar => resultado == 'SELECCIONAR';
  bool get esConfirmado => resultado == 'CONFIRMADO';

  factory EscaneoPickingResultado.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    return EscaneoPickingResultado(
      resultado: (data['resultado'] ?? '').toString(),
      tipo: (data['tipo'] ?? '').toString(),
      codigo: (data['codigo'] ?? '').toString(),
      mensaje: (data['mensaje'] ?? '').toString(),
      lineas: ((data['lineas'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => OrdenLinea.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      avance: OrdenAvance.fromJson(
        Map<String, dynamic>.from(data['avance'] as Map),
      ),
    );
  }
}

class ConfirmarPickingResultado {
  const ConfirmarPickingResultado({
    required this.linea,
    required this.avance,
  });

  final OrdenLinea linea;
  final OrdenAvance avance;

  factory ConfirmarPickingResultado.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    return ConfirmarPickingResultado(
      linea: OrdenLinea.fromJson(
        Map<String, dynamic>.from(data['linea'] as Map),
      ),
      avance: OrdenAvance.fromJson(
        Map<String, dynamic>.from(data['avance'] as Map),
      ),
    );
  }
}

class HistorialEscaneoItem {
  const HistorialEscaneoItem({
    required this.codigo,
    required this.mensaje,
    required this.esExito,
    required this.hora,
    this.codigoTecnico,
  });

  final String codigo;
  final String mensaje;
  final bool esExito;
  final DateTime hora;
  final String? codigoTecnico;
}
