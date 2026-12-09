import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/connectivity_service.dart';
import '../../../core/widgets/barra_estado.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/tarjeta_info.dart';
import '../../../shared/providers/session_provider.dart';
import '../../../theme/app_theme.dart';

/// Cambio obligatorio de contraseña temporal o cambio voluntario (`PUT /api/v1/auth/password`).
class CambiarPasswordPage extends StatefulWidget {
  const CambiarPasswordPage({
    super.key,
    this.obligatorio = true,
  });

  final bool obligatorio;

  @override
  State<CambiarPasswordPage> createState() => _CambiarPasswordPageState();
}

class _CambiarPasswordPageState extends State<CambiarPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _actualCtrl = TextEditingController();
  final _nuevaCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _obscureActual = true;
  bool _obscureNueva = true;
  bool _obscureConfirm = true;
  String? _idempotencyKey;

  @override
  void dispose() {
    _actualCtrl.dispose();
    _nuevaCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    _idempotencyKey ??= const Uuid().v4();

    final session = context.read<SessionProvider>();
    final ok = await session.changePassword(
      passwordActual: _actualCtrl.text,
      password: _nuevaCtrl.text,
      passwordConfirmation: _confirmCtrl.text,
      idempotencyKey: _idempotencyKey,
    );

    if (ok) {
      _idempotencyKey = null;
      if (mounted && !widget.obligatorio) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Contraseña actualizada correctamente.'),
            backgroundColor: KosmosColors.success,
          ),
        );
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>();
    final isOnline = context.watch<ConnectivityService>().isOnline;

    final errActual = session.fieldErrors['password_actual']?.firstOrNull;
    final errNueva = session.fieldErrors['password']?.firstOrNull;

    return KosmosScaffold(
      titulo: 'Cambiar contraseña',
      subtitulo: widget.obligatorio ? 'Cambio obligatorio antes de operar' : null,
      showBack: !widget.obligatorio,
      showLogout: true,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: TarjetaInfo(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.obligatorio) ...[
                      FranjaResultado(
                        resultado: ResultadoMensaje.advertencia(
                          'Debe cambiar su contraseña temporal para acceder a las operaciones de bodega.',
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (session.errorMessage != null) ...[
                      FranjaResultado(
                        resultado: ResultadoMensaje.error(session.errorMessage!),
                      ),
                      const SizedBox(height: 14),
                    ],
                    const Text(
                      'La nueva clave debe tener mínimo 8 caracteres, incluir letras y números, y ser diferente a la actual.',
                      style: TextStyle(
                        fontSize: 15,
                        color: KosmosColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _actualCtrl,
                      obscureText: _obscureActual,
                      enabled: !session.isLoading && isOnline,
                      decoration: InputDecoration(
                        labelText: 'Clave actual',
                        errorText: errActual,
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => _obscureActual = !_obscureActual),
                          icon: Icon(
                            _obscureActual
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (v) => (v == null || v.isEmpty)
                          ? 'Ingrese la clave actual.'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _nuevaCtrl,
                      obscureText: _obscureNueva,
                      enabled: !session.isLoading && isOnline,
                      decoration: InputDecoration(
                        labelText: 'Nueva clave',
                        errorText: errNueva,
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => _obscureNueva = !_obscureNueva),
                          icon: Icon(
                            _obscureNueva
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (v) {
                        if (v == null || v.length < 8) {
                          return 'Mínimo 8 caracteres.';
                        }
                        if (!RegExp(r'[A-Za-z]').hasMatch(v) ||
                            !RegExp(r'[0-9]').hasMatch(v)) {
                          return 'Debe combinar letras y números.';
                        }
                        if (v == _actualCtrl.text) {
                          return 'Debe ser diferente a la clave actual.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _confirmCtrl,
                      obscureText: _obscureConfirm,
                      enabled: !session.isLoading && isOnline,
                      decoration: InputDecoration(
                        labelText: 'Confirmación',
                        suffixIcon: IconButton(
                          onPressed: () => setState(
                            () => _obscureConfirm = !_obscureConfirm,
                          ),
                          icon: Icon(
                            _obscureConfirm
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (v) {
                        if (v != _nuevaCtrl.text) {
                          return 'La confirmación no coincide.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),
                    BotonGrande(
                      texto: 'Guardar nueva clave',
                      icono: Icons.lock_reset,
                      loading: session.isLoading,
                      onPressed: isOnline ? _submit : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
