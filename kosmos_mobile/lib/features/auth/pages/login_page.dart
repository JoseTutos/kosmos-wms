import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/config_service.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/widgets/banner_sin_conexion.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/tarjeta_info.dart';
import '../../../shared/providers/session_provider.dart';
import '../../../theme/app_theme.dart';
import '../widgets/configuracion_tecnica_dialog.dart';

/// Pantalla de acceso exclusivo para operarios (`POST /api/v1/auth/login`).
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final session = context.read<SessionProvider>();
    await session.login(
      email: _emailCtrl.text,
      password: _passwordCtrl.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>();
    final connectivity = context.watch<ConnectivityService>();
    final config = context.watch<ConfigService>().config;
    final isOnline = connectivity.isOnline;

    final emailError = session.fieldErrors['email']?.firstOrNull;
    final passwordError = session.fieldErrors['password']?.firstOrNull;

    return Scaffold(
      backgroundColor: KosmosColors.background,
      body: SafeArea(
        child: Column(
          children: [
            BannerSinConexion(
              isOnline: isOnline,
              checking: connectivity.checking,
              onRetry: () => connectivity.checkNow(),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 22,
                          ),
                          decoration: BoxDecoration(
                            color: KosmosColors.headerDark,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: KosmosColors.primaryBlue,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.warehouse_outlined,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(width: 14),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'KOSMOS',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 24,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.4,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'App de bodega · solo operarios',
                                      style: TextStyle(
                                        color: Color(0xFFD1D5DB),
                                        fontSize: 15,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Configuración técnica',
                                onPressed: () =>
                                    ConfiguracionTecnicaDialog.abrir(context),
                                icon: const Icon(
                                  Icons.settings_outlined,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        TarjetaInfo(
                          padding: const EdgeInsets.all(20),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text(
                                  'Iniciar sesión',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    color: KosmosColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                if (session.noticeMessage != null) ...[
                                  FranjaResultado(
                                    resultado: ResultadoMensaje.advertencia(
                                      session.noticeMessage!,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                ],
                                if (session.errorMessage != null) ...[
                                  FranjaResultado(
                                    resultado: ResultadoMensaje.error(
                                      session.errorMessage!,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                ],
                                TextFormField(
                                  controller: _emailCtrl,
                                  enabled: !session.isLoading && isOnline,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autocorrect: false,
                                  decoration: InputDecoration(
                                    labelText: 'Usuario o correo',
                                    hintText: 'operario@empresa.com',
                                    prefixIcon: const Icon(Icons.person_outline),
                                    errorText: emailError,
                                  ),
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return 'Ingrese su correo de usuario.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _passwordCtrl,
                                  enabled: !session.isLoading && isOnline,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.done,
                                  decoration: InputDecoration(
                                    labelText: 'Clave',
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    errorText: passwordError,
                                    suffixIcon: IconButton(
                                      onPressed: () {
                                        setState(() {
                                          _obscurePassword = !_obscurePassword;
                                        });
                                      },
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                    ),
                                  ),
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Ingrese su clave.';
                                    }
                                    return null;
                                  },
                                  onFieldSubmitted: (_) {
                                    if (isOnline && !session.isLoading) {
                                      _submit();
                                    }
                                  },
                                ),
                                const SizedBox(height: 20),
                                BotonGrande(
                                  texto: 'Entrar',
                                  icono: Icons.login,
                                  loading: session.isLoading,
                                  onPressed: isOnline ? _submit : null,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TarjetaInfo(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isOnline
                                    ? Icons.check_circle
                                    : Icons.error_outline,
                                color: isOnline
                                    ? KosmosColors.success
                                    : KosmosColors.error,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isOnline
                                          ? 'Servidor disponible'
                                          : 'Servidor sin conexión',
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: KosmosColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      config.normalizedBaseUrl,
                                      style: KosmosTypography.mono(
                                        fontSize: 12.5,
                                        color: KosmosColors.textSecondary,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: connectivity.checking
                                    ? null
                                    : () => connectivity.checkNow(),
                                child: const Text('Verificar'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
