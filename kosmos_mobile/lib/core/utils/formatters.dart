/// Utilidades de formato para cantidades en milésimas y textos en español de Colombia.
abstract final class KosmosFormatters {
  /// Convierte `"10.000"` en `"10"`, `"2.500"` en `"2,5"`, `"1.250"` en `"1,25"`.
  static String cantidad(dynamic valor, {String? unidad}) {
    if (valor == null) return '-';
    final raw = valor.toString().trim();
    if (raw.isEmpty) return '-';

    final normalized = raw.contains(',')
        ? raw.replaceAll('.', '').replaceAll(',', '.')
        : raw;
    final parsed = double.tryParse(normalized);
    if (parsed == null) return raw;

    String texto;
    if (unidad == 'UND' || parsed == parsed.roundToDouble()) {
      texto = parsed.round().toString();
    } else {
      texto = parsed.toStringAsFixed(3);
      texto = texto.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
      texto = texto.replaceAll('.', ',');
    }
    return unidad != null && unidad.isNotEmpty ? '$texto $unidad' : texto;
  }

  /// Convierte entrada del usuario (`"2,5"` o `"2.5"`) a formato decimal para la API (`"2.5"`).
  static String toApiDecimal(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.contains(',')) {
      return trimmed.replaceAll('.', '').replaceAll(',', '.');
    }
    return trimmed;
  }

  /// Parseo seguro a double de valores devueltos por Laravel (`"10.000"` o num).
  static double parseDouble(dynamic valor) {
    if (valor == null) return 0;
    if (valor is num) return valor.toDouble();
    final s = valor.toString().trim().replaceAll(',', '.');
    return double.tryParse(s) ?? 0;
  }

  /// Formatea fecha ISO-8601 o YYYY-MM-DD a `dd/MM/yyyy` o `dd/MM/yyyy HH:mm`.
  static String fechaHora(String? iso, {bool incluirHora = true}) {
    if (iso == null || iso.trim().isEmpty) return '-';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    final local = dt.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final y = local.year.toString();
    if (!incluirHora) return '$d/$m/$y';
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$d/$m/$y $hh:$mm';
  }
}
