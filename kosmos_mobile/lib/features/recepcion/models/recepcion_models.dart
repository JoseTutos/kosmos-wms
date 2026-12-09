import '../../../core/printing/etiqueta_model.dart';

class ClienteResumen {
  const ClienteResumen({
    required this.codigo,
    required this.razonSocial,
  });

  final String codigo;
  final String razonSocial;

  factory ClienteResumen.fromJson(Map<String, dynamic> json) {
    return ClienteResumen(
      codigo: (json['codigo'] ?? json['codigo_corto'] ?? '').toString(),
      razonSocial: (json['razon_social'] ?? '').toString(),
    );
  }
}

class BlResumen {
  const BlResumen({
    required this.id,
    required this.numeroBl,
    required this.estado,
    required this.bultosEsperados,
    this.fechaIngreso,
    this.facturaComercial,
    this.cliente,
  });

  final int id;
  final String numeroBl;
  final String estado;
  final int bultosEsperados;
  final String? fechaIngreso;
  final String? facturaComercial;
  final ClienteResumen? cliente;

  factory BlResumen.fromJson(Map<String, dynamic> json) {
    return BlResumen(
      id: (json['id'] as num).toInt(),
      numeroBl: (json['numero_bl'] ?? '').toString(),
      estado: (json['estado'] ?? '').toString(),
      bultosEsperados: (json['bultos_esperados'] as num?)?.toInt() ?? 0,
      fechaIngreso: json['fecha_ingreso']?.toString(),
      facturaComercial: json['factura_comercial']?.toString(),
      cliente: json['cliente'] is Map
          ? ClienteResumen.fromJson(
              Map<String, dynamic>.from(json['cliente'] as Map),
            )
          : null,
    );
  }
}

class BlBultosResumen {
  const BlBultosResumen({
    required this.recibidos,
    required this.esperados,
    required this.diferencia,
    required this.sinPallet,
  });

  final int recibidos;
  final int esperados;
  final int diferencia;
  final int sinPallet;

  factory BlBultosResumen.fromJson(Map<String, dynamic> json) {
    return BlBultosResumen(
      recibidos: (json['recibidos'] as num?)?.toInt() ?? 0,
      esperados: (json['esperados'] as num?)?.toInt() ?? 0,
      diferencia: (json['diferencia'] as num?)?.toInt() ?? 0,
      sinPallet: (json['sin_pallet'] as num?)?.toInt() ?? 0,
    );
  }
}

class BlUnidadesResumen {
  const BlUnidadesResumen({
    required this.recibidas,
    required this.esperadas,
  });

  final String recibidas;
  final String esperadas;

  factory BlUnidadesResumen.fromJson(Map<String, dynamic> json) {
    return BlUnidadesResumen(
      recibidas: (json['recibidas'] ?? '0').toString(),
      esperadas: (json['esperadas'] ?? '0').toString(),
    );
  }
}

class BlPesoResumen {
  const BlPesoResumen({
    required this.recibido,
    required this.esperado,
    required this.diferencia,
    required this.toleranciaPct,
    required this.dentroDeTolerancia,
  });

  final String recibido;
  final String esperado;
  final String diferencia;
  final String toleranciaPct;
  final bool dentroDeTolerancia;

  factory BlPesoResumen.fromJson(Map<String, dynamic> json) {
    return BlPesoResumen(
      recibido: (json['recibido'] ?? '0').toString(),
      esperado: (json['esperado'] ?? '0').toString(),
      diferencia: (json['diferencia'] ?? '0').toString(),
      toleranciaPct: (json['tolerancia_pct'] ?? '5').toString(),
      dentroDeTolerancia: json['dentro_de_tolerancia'] == true,
    );
  }
}

class BlPalletsResumen {
  const BlPalletsResumen({
    required this.abiertos,
    required this.cerrados,
    required this.ubicados,
  });

  final int abiertos;
  final int cerrados;
  final int ubicados;

  int get total => abiertos + cerrados + ubicados;

  factory BlPalletsResumen.fromJson(Map<String, dynamic> json) {
    return BlPalletsResumen(
      abiertos: (json['abiertos'] as num?)?.toInt() ?? 0,
      cerrados: (json['cerrados'] as num?)?.toInt() ?? 0,
      ubicados: (json['ubicados'] as num?)?.toInt() ?? 0,
    );
  }
}

class ProductoManifiesto {
  const ProductoManifiesto({
    required this.productoId,
    required this.sku,
    required this.descripcion,
    required this.unidad,
    required this.esperadas,
    required this.recibidas,
    required this.diferencia,
  });

  final int productoId;
  final String sku;
  final String descripcion;
  final String unidad;
  final String esperadas;
  final String recibidas;
  final String diferencia;

  bool get esEntero => unidad.toUpperCase() == 'UND';

  factory ProductoManifiesto.fromJson(Map<String, dynamic> json) {
    return ProductoManifiesto(
      productoId: (json['producto_id'] as num).toInt(),
      sku: (json['sku'] ?? '').toString(),
      descripcion: (json['descripcion'] ?? '').toString(),
      unidad: (json['unidad'] ?? 'UND').toString(),
      esperadas: (json['esperadas'] ?? '0').toString(),
      recibidas: (json['recibidas'] ?? '0').toString(),
      diferencia: (json['diferencia'] ?? '0').toString(),
    );
  }
}

class BlRecepcion {
  const BlRecepcion({
    required this.blId,
    required this.numeroBl,
    required this.estado,
    required this.cliente,
    required this.bultos,
    required this.unidades,
    required this.pesoKg,
    required this.pallets,
    required this.productos,
    required this.requiereObservacion,
    required this.puedeFinalizar,
  });

  final int blId;
  final String numeroBl;
  final String estado;
  final ClienteResumen? cliente;
  final BlBultosResumen bultos;
  final BlUnidadesResumen unidades;
  final BlPesoResumen pesoKg;
  final BlPalletsResumen pallets;
  final List<ProductoManifiesto> productos;
  final bool requiereObservacion;
  final bool puedeFinalizar;

  bool get estaProgramado => estado == 'PROGRAMADO';
  bool get estaEnRecepcion => estado == 'EN_RECEPCION';
  bool get estaRecibido => estado == 'RECIBIDO';

  factory BlRecepcion.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    final blMap = Map<String, dynamic>.from(data['bl'] as Map);

    return BlRecepcion(
      blId: (blMap['id'] as num).toInt(),
      numeroBl: (blMap['numero_bl'] ?? '').toString(),
      estado: (blMap['estado'] ?? '').toString(),
      cliente: blMap['cliente'] is Map
          ? ClienteResumen.fromJson(
              Map<String, dynamic>.from(blMap['cliente'] as Map),
            )
          : null,
      bultos: BlBultosResumen.fromJson(
        Map<String, dynamic>.from(data['bultos'] as Map),
      ),
      unidades: BlUnidadesResumen.fromJson(
        Map<String, dynamic>.from(data['unidades'] as Map),
      ),
      pesoKg: BlPesoResumen.fromJson(
        Map<String, dynamic>.from(data['peso_kg'] as Map),
      ),
      pallets: BlPalletsResumen.fromJson(
        Map<String, dynamic>.from(data['pallets'] as Map),
      ),
      productos: ((data['productos'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => ProductoManifiesto.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      requiereObservacion: data['requiere_observacion'] == true,
      puedeFinalizar: data['puede_finalizar'] == true,
    );
  }
}

class BultoLinea {
  const BultoLinea({
    required this.productoId,
    required this.sku,
    required this.descripcion,
    required this.unidad,
    required this.cantidad,
  });

  final int productoId;
  final String sku;
  final String descripcion;
  final String unidad;
  final String cantidad;

  factory BultoLinea.fromJson(Map<String, dynamic> json) {
    return BultoLinea(
      productoId: (json['producto_id'] as num?)?.toInt() ?? 0,
      sku: (json['sku'] ?? '').toString(),
      descripcion: (json['descripcion'] ?? '').toString(),
      unidad: (json['unidad'] ?? 'UND').toString(),
      cantidad: (json['cantidad'] ?? '0').toString(),
    );
  }
}

class BultoModel {
  const BultoModel({
    required this.codigo,
    required this.estado,
    required this.pesoBrutoKg,
    required this.lineas,
    this.pallet,
  });

  final String codigo;
  final String estado;
  final String pesoBrutoKg;
  final String? pallet;
  final List<BultoLinea> lineas;

  bool get esRecibido => estado == 'RECIBIDO';
  bool get esAnulado => estado == 'ANULADO';

  factory BultoModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    return BultoModel(
      codigo: (data['codigo'] ?? '').toString(),
      estado: (data['estado'] ?? '').toString(),
      pesoBrutoKg: (data['peso_bruto_kg'] ?? '0').toString(),
      pallet: data['pallet']?.toString(),
      lineas: ((data['lineas'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => BultoLinea.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class RegistrarBultosResultado {
  const RegistrarBultosResultado({
    required this.bultos,
    required this.etiquetas,
    required this.recepcion,
  });

  final List<BultoModel> bultos;
  final List<EtiquetaZpl> etiquetas;
  final BlRecepcion recepcion;

  factory RegistrarBultosResultado.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    return RegistrarBultosResultado(
      bultos: ((data['bultos'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => BultoModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      etiquetas: ((data['etiquetas'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => EtiquetaZpl.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      recepcion: BlRecepcion.fromJson(
        Map<String, dynamic>.from(data['recepcion'] as Map),
      ),
    );
  }
}

class AnularBultoResultado {
  const AnularBultoResultado({
    required this.bulto,
    required this.recepcion,
  });

  final BultoModel bulto;
  final BlRecepcion recepcion;

  factory AnularBultoResultado.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    return AnularBultoResultado(
      bulto: BultoModel.fromJson(Map<String, dynamic>.from(data['bulto'] as Map)),
      recepcion: BlRecepcion.fromJson(
        Map<String, dynamic>.from(data['recepcion'] as Map),
      ),
    );
  }
}

class PalletBlRef {
  const PalletBlRef({required this.id, required this.numeroBl});
  final int id;
  final String numeroBl;

  factory PalletBlRef.fromJson(Map<String, dynamic> json) {
    return PalletBlRef(
      id: (json['id'] as num).toInt(),
      numeroBl: (json['numero_bl'] ?? '').toString(),
    );
  }
}

class PalletModel {
  const PalletModel({
    required this.codigo,
    required this.estado,
    required this.bultos,
    required this.totalBultos,
    this.bl,
    this.bodega,
    this.ubicacion,
    this.referenciaUbicacion,
  });

  final String codigo;
  final String estado;
  final PalletBlRef? bl;
  final String? bodega;
  final String? ubicacion;
  final String? referenciaUbicacion;
  final List<String> bultos;
  final int totalBultos;

  bool get estaAbierto => estado == 'ABIERTO';
  bool get estaCerrado => estado == 'CERRADO';
  bool get estaUbicado => estado == 'UBICADO';
  bool get estaDespachado => estado == 'DESPACHADO';

  factory PalletModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    final bultosList = ((data['bultos'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList();
    return PalletModel(
      codigo: (data['codigo'] ?? '').toString(),
      estado: (data['estado'] ?? '').toString(),
      bl: data['bl'] is Map
          ? PalletBlRef.fromJson(Map<String, dynamic>.from(data['bl'] as Map))
          : null,
      bodega: data['bodega']?.toString(),
      ubicacion: data['ubicacion']?.toString(),
      referenciaUbicacion: data['referencia_ubicacion']?.toString(),
      bultos: bultosList,
      totalBultos: (data['total_bultos'] as num?)?.toInt() ?? bultosList.length,
    );
  }
}

class CrearPalletResultado {
  const CrearPalletResultado({
    required this.pallet,
    required this.etiqueta,
  });

  final PalletModel pallet;
  final EtiquetaZpl etiqueta;

  factory CrearPalletResultado.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    return CrearPalletResultado(
      pallet: PalletModel.fromJson(
        Map<String, dynamic>.from(data['pallet'] as Map),
      ),
      etiqueta: EtiquetaZpl.fromJson(
        Map<String, dynamic>.from(data['etiqueta'] as Map),
      ),
    );
  }
}
