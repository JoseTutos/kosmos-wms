import '../../recepcion/models/recepcion_models.dart';

class BodegaOcupacion {
  const BodegaOcupacion({
    required this.codigo,
    required this.nombre,
    required this.tamanoM2,
    required this.m2Ocupados,
    required this.porcentajeOcupacion,
  });

  final String codigo;
  final String nombre;
  final String tamanoM2;
  final String m2Ocupados;
  final String porcentajeOcupacion;

  factory BodegaOcupacion.fromJson(Map<String, dynamic> json) {
    return BodegaOcupacion(
      codigo: (json['codigo'] ?? '').toString(),
      nombre: (json['nombre'] ?? '').toString(),
      tamanoM2: (json['tamano_m2'] ?? '0').toString(),
      m2Ocupados: (json['m2_ocupados'] ?? '0').toString(),
      porcentajeOcupacion: (json['porcentaje_ocupacion'] ?? '0').toString(),
    );
  }
}

class DestinoBodega extends BodegaOcupacion {
  const DestinoBodega({
    required super.codigo,
    required super.nombre,
    required super.tamanoM2,
    required super.m2Ocupados,
    required super.porcentajeOcupacion,
    required this.manejaUbicaciones,
    required this.ubicaciones,
  });

  final bool manejaUbicaciones;
  final List<String> ubicaciones;

  factory DestinoBodega.fromJson(Map<String, dynamic> json) {
    return DestinoBodega(
      codigo: (json['codigo'] ?? '').toString(),
      nombre: (json['nombre'] ?? '').toString(),
      tamanoM2: (json['tamano_m2'] ?? '0').toString(),
      m2Ocupados: (json['m2_ocupados'] ?? '0').toString(),
      porcentajeOcupacion: (json['porcentaje_ocupacion'] ?? '0').toString(),
      manejaUbicaciones: json['maneja_ubicaciones'] == true,
      ubicaciones: ((json['ubicaciones'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class UbicacionResultado {
  const UbicacionResultado({
    required this.operacion,
    required this.pallet,
    required this.bodega,
    this.bodegaOrigen,
    required this.alertaSobrecupo,
    required this.mensaje,
  });

  final String operacion; // UBICACION | TRASLADO
  final PalletModel pallet;
  final BodegaOcupacion bodega;
  final BodegaOcupacion? bodegaOrigen;
  final bool alertaSobrecupo;
  final String mensaje;

  factory UbicacionResultado.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    return UbicacionResultado(
      operacion: (data['operacion'] ?? 'UBICACION').toString(),
      pallet: PalletModel.fromJson(
        Map<String, dynamic>.from(data['pallet'] as Map),
      ),
      bodega: BodegaOcupacion.fromJson(
        Map<String, dynamic>.from(data['bodega'] as Map),
      ),
      bodegaOrigen: data['bodega_origen'] is Map
          ? BodegaOcupacion.fromJson(
              Map<String, dynamic>.from(data['bodega_origen'] as Map),
            )
          : null,
      alertaSobrecupo: data['alerta_sobrecupo'] == true,
      mensaje: (data['mensaje'] ?? 'Pallet ubicado.').toString(),
    );
  }
}
