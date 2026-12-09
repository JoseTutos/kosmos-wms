/// Resultado de `GET /api/v1/escaneos/{codigo}` (D14).
class EscaneoResultado {
  const EscaneoResultado({
    required this.tipo,
    required this.codigo,
    required this.datos,
  });

  final String tipo; // pallet | bulto | serial | ubicacion | bodega
  final String codigo;
  final Map<String, dynamic> datos;

  factory EscaneoResultado.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    return EscaneoResultado(
      tipo: (data['tipo'] ?? '').toString(),
      codigo: (data['codigo'] ?? '').toString(),
      datos: data['datos'] is Map
          ? Map<String, dynamic>.from(data['datos'] as Map)
          : const {},
    );
  }

  bool get isPallet => tipo == 'pallet';
  bool get isBulto => tipo == 'bulto';
  bool get isSerial => tipo == 'serial';
  bool get isUbicacion => tipo == 'ubicacion';
  bool get isBodega => tipo == 'bodega';
}
