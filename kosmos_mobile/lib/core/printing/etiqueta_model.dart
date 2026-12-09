/// Etiqueta devuelta por la API (`EtiquetaResource`: `{ tipo, codigo, formato: "ZPL", contenido }`).
class EtiquetaZpl {
  const EtiquetaZpl({
    required this.tipo,
    required this.codigo,
    required this.formato,
    required this.contenido,
  });

  final String tipo;
  final String codigo;
  final String formato;
  final String contenido;

  factory EtiquetaZpl.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    return EtiquetaZpl(
      tipo: (data['tipo'] ?? '').toString(),
      codigo: (data['codigo'] ?? '').toString(),
      formato: (data['formato'] ?? 'ZPL').toString(),
      contenido: (data['contenido'] ?? data['zpl'] ?? '').toString(),
    );
  }
}
