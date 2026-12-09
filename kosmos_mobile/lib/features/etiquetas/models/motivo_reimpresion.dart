/// Motivos oficiales de reimpresión (`App\Enums\MotivoReimpresion`).
enum MotivoReimpresion {
  danada('DANADA', 'Dañada'),
  noImprimio('NO_IMPRIMIO', 'No imprimió'),
  ilegible('ILEGIBLE', 'Ilegible'),
  otro('OTRO', 'Otro');

  const MotivoReimpresion(this.apiValue, this.etiqueta);

  final String apiValue;
  final String etiqueta;
}
