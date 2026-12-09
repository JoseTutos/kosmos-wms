/// Modelo de usuario autenticado (`UsuarioResource`).
class Usuario {
  const Usuario({
    required this.id,
    required this.nombre,
    required this.email,
    required this.rol,
    required this.debeCambiarPassword,
  });

  final int id;
  final String nombre;
  final String email;
  final String rol;
  final bool debeCambiarPassword;

  bool get esOperario => rol.toUpperCase() == 'OPERARIO';

  factory Usuario.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    return Usuario(
      id: (data['id'] as num).toInt(),
      nombre: (data['nombre'] ?? '').toString(),
      email: (data['email'] ?? '').toString(),
      rol: (data['rol'] ?? '').toString(),
      debeCambiarPassword: data['debe_cambiar_password'] == true,
    );
  }

  Usuario copyWith({bool? debeCambiarPassword}) {
    return Usuario(
      id: id,
      nombre: nombre,
      email: email,
      rol: rol,
      debeCambiarPassword: debeCambiarPassword ?? this.debeCambiarPassword,
    );
  }
}
