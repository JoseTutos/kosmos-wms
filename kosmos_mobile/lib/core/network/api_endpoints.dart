/// Rutas exactas de `/api/v1` definidas en `routes/api.php`.
abstract final class ApiEndpoints {
  // Autenticación
  static const String login = '/auth/login';
  static const String me = '/auth/me';
  static const String logout = '/auth/logout';
  static const String password = '/auth/password';

  // Recepción y bultos (CUS-006)
  static const String recepciones = '/recepciones';
  static String recepcion(int blId) => '/recepciones/$blId';
  static String iniciarRecepcion(int blId) => '/recepciones/$blId/iniciar';
  static String registrarBulto(int blId) => '/recepciones/$blId/bultos';
  static String finalizarRecepcion(int blId) => '/recepciones/$blId/finalizar';
  static String bulto(String codigo) =>
      '/bultos/${Uri.encodeComponent(codigo)}';
  static String anularBulto(String codigo) =>
      '/bultos/${Uri.encodeComponent(codigo)}/anular';

  // Pallets (CUS-006)
  static String crearPallet(int blId) => '/recepciones/$blId/pallets';
  static String pallet(String codigo) =>
      '/pallets/${Uri.encodeComponent(codigo)}';
  static String palletBultos(String codigo) =>
      '/pallets/${Uri.encodeComponent(codigo)}/bultos';
  static String palletRetirar(String codigo) =>
      '/pallets/${Uri.encodeComponent(codigo)}/retirar';
  static String palletCerrar(String codigo) =>
      '/pallets/${Uri.encodeComponent(codigo)}/cerrar';
  static String palletReabrir(String codigo) =>
      '/pallets/${Uri.encodeComponent(codigo)}/reabrir';

  // Etiquetas (CUS-007)
  static const String reimprimirEtiqueta = '/etiquetas/reimprimir';

  // Escaneo D14 y Ubicación / Traslado (CUS-008)
  static String escaneo(String codigo) {
    final encoded = codigo.trim().split('/').map(Uri.encodeComponent).join('/');
    return '/escaneos/$encoded';
  }

  static const String almacenamientoDestinos = '/almacenamiento/destinos';
  static const String ubicar = '/almacenamiento/ubicar';

  // Aforo (CUS-009)
  static const String aforos = '/aforos';
  static String aforo(int id) => '/aforos/$id';
  static String aforoConteos(int id) => '/aforos/$id/conteos';
  static String aforoSeriales(int id) => '/aforos/$id/seriales';

  // Picking y despacho (CUS-014)
  static const String picking = '/picking';
  static String pickingOrden(int id) => '/picking/$id';
  static String pickingTomar(int id) => '/picking/$id/tomar';
  static String pickingEscanear(int id) => '/picking/$id/escanear';
  static String pickingConfirmar(int id) => '/picking/$id/confirmar';
  static String pickingFinalizar(int id) => '/picking/$id/finalizar';
  static String pickingNota(int id) => '/picking/$id/nota';
}
