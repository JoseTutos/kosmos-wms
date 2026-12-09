import '../../../core/printing/etiqueta_model.dart';

class AforoBlRef {
  const AforoBlRef({
    required this.id,
    required this.numeroBl,
    this.cliente,
  });

  final int id;
  final String numeroBl;
  final String? cliente;

  factory AforoBlRef.fromJson(Map<String, dynamic> json) {
    return AforoBlRef(
      id: (json['id'] as num).toInt(),
      numeroBl: (json['numero_bl'] ?? '').toString(),
      cliente: json['cliente']?.toString(),
    );
  }
}

class AforoDetalleModel {
  const AforoDetalleModel({
    required this.id,
    required this.bulto,
    this.pallet,
    this.bodega,
    required this.sku,
    required this.descripcion,
    required this.unidadMedida,
    required this.serializable,
    required this.cantidadManifiesto,
    this.cantidadContada,
    this.diferencia,
    required this.seriales,
  });

  final int id;
  final String bulto;
  final String? pallet;
  final String? bodega;
  final String sku;
  final String descripcion;
  final String unidadMedida;
  final bool serializable;
  final String cantidadManifiesto;
  final String? cantidadContada;
  final String? diferencia;
  final int seriales;

  bool get estaContada => cantidadContada != null;
  bool get esEntero => unidadMedida.toUpperCase() == 'UND';

  factory AforoDetalleModel.fromJson(Map<String, dynamic> json) {
    return AforoDetalleModel(
      id: (json['id'] as num).toInt(),
      bulto: (json['bulto'] ?? '').toString(),
      pallet: json['pallet']?.toString(),
      bodega: json['bodega']?.toString(),
      sku: (json['sku'] ?? '').toString(),
      descripcion: (json['descripcion'] ?? '').toString(),
      unidadMedida: (json['unidad_medida'] ?? 'UND').toString(),
      serializable: json['serializable'] == true,
      cantidadManifiesto: (json['cantidad_manifiesto'] ?? '0').toString(),
      cantidadContada: json['cantidad_contada']?.toString(),
      diferencia: json['diferencia']?.toString(),
      seriales: (json['seriales'] as num?)?.toInt() ?? 0,
    );
  }

  AforoDetalleModel copyWith({int? seriales}) {
    return AforoDetalleModel(
      id: id,
      bulto: bulto,
      pallet: pallet,
      bodega: bodega,
      sku: sku,
      descripcion: descripcion,
      unidadMedida: unidadMedida,
      serializable: serializable,
      cantidadManifiesto: cantidadManifiesto,
      cantidadContada: cantidadContada,
      diferencia: diferencia,
      seriales: seriales ?? this.seriales,
    );
  }
}

class AforoModel {
  const AforoModel({
    required this.id,
    required this.codigo,
    required this.estado,
    this.bl,
    required this.lineasTotal,
    required this.lineasContadas,
    this.creadoEn,
    this.detalles = const [],
  });

  final int id;
  final String codigo;
  final String estado;
  final AforoBlRef? bl;
  final int lineasTotal;
  final int lineasContadas;
  final String? creadoEn;
  final List<AforoDetalleModel> detalles;

  bool get estaEnProceso => estado == 'EN_PROCESO';

  factory AforoModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    return AforoModel(
      id: (data['id'] as num).toInt(),
      codigo: (data['codigo'] ?? '').toString(),
      estado: (data['estado'] ?? '').toString(),
      bl: data['bl'] is Map
          ? AforoBlRef.fromJson(Map<String, dynamic>.from(data['bl'] as Map))
          : null,
      lineasTotal: (data['lineas_total'] as num?)?.toInt() ?? 0,
      lineasContadas: (data['lineas_contadas'] as num?)?.toInt() ?? 0,
      creadoEn: data['creado_en']?.toString(),
      detalles: ((data['detalles'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => AforoDetalleModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }

  AforoModel copyWith({
    int? lineasTotal,
    int? lineasContadas,
    List<AforoDetalleModel>? detalles,
  }) {
    return AforoModel(
      id: id,
      codigo: codigo,
      estado: estado,
      bl: bl,
      lineasTotal: lineasTotal ?? this.lineasTotal,
      lineasContadas: lineasContadas ?? this.lineasContadas,
      creadoEn: creadoEn,
      detalles: detalles ?? this.detalles,
    );
  }
}

class ConteoResultado {
  const ConteoResultado({
    required this.detalle,
    required this.lineasTotal,
    required this.lineasContadas,
  });

  final AforoDetalleModel detalle;
  final int lineasTotal;
  final int lineasContadas;

  factory ConteoResultado.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    final avance = Map<String, dynamic>.from(data['avance'] as Map);
    return ConteoResultado(
      detalle: AforoDetalleModel.fromJson(
        Map<String, dynamic>.from(data['detalle'] as Map),
      ),
      lineasTotal: (avance['lineas_total'] as num?)?.toInt() ?? 0,
      lineasContadas: (avance['lineas_contadas'] as num?)?.toInt() ?? 0,
    );
  }
}

class SerialGenerado {
  const SerialGenerado({
    required this.codigo,
    required this.zpl,
  });

  final String codigo;
  final String zpl;

  EtiquetaZpl toEtiqueta() => EtiquetaZpl(
        tipo: 'serial',
        codigo: codigo,
        formato: 'ZPL',
        contenido: zpl,
      );

  factory SerialGenerado.fromJson(Map<String, dynamic> json) {
    return SerialGenerado(
      codigo: (json['codigo'] ?? '').toString(),
      zpl: (json['zpl'] ?? '').toString(),
    );
  }
}

class GenerarSerialesResultado {
  const GenerarSerialesResultado({
    required this.detalleId,
    required this.sku,
    required this.total,
    required this.seriales,
  });

  final int detalleId;
  final String sku;
  final int total;
  final List<SerialGenerado> seriales;

  factory GenerarSerialesResultado.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    return GenerarSerialesResultado(
      detalleId: (data['detalle_id'] as num).toInt(),
      sku: (data['sku'] ?? '').toString(),
      total: (data['total'] as num?)?.toInt() ?? 0,
      seriales: ((data['seriales'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => SerialGenerado.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}
