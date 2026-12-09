import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/config/config_service.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/security/device_security_service.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../theme/app_theme.dart';

/// Acceso protegido por PIN a la configuración técnica de servidor, CA pública, impresora ZPL y kiosco.
class ConfiguracionTecnicaDialog extends StatefulWidget {
  const ConfiguracionTecnicaDialog({super.key});

  static Future<void> abrir(BuildContext context) async {
    final configService = context.read<ConfigService>();
    final authorized = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _PinTecnicoDialog(configService: configService),
    );

    if (authorized == true && context.mounted) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const ConfiguracionTecnicaDialog(),
      );
    }
  }

  @override
  State<ConfiguracionTecnicaDialog> createState() =>
      _ConfiguracionTecnicaDialogState();
}

class _PinTecnicoDialog extends StatefulWidget {
  const _PinTecnicoDialog({required this.configService});

  final ConfigService configService;

  @override
  State<_PinTecnicoDialog> createState() => _PinTecnicoDialogState();
}

class _PinTecnicoDialogState extends State<_PinTecnicoDialog> {
  final _pinController = TextEditingController();
  String? _pinError;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _validarPin() async {
    final ok = await widget.configService.verifyPin(_pinController.text);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _pinError = 'PIN incorrecto.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'Acceso técnico protegido',
        style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Ingrese el PIN técnico para modificar parámetros de conexión, impresora o certificado CA.',
            style: TextStyle(fontSize: 15, color: KosmosColors.textSecondary),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pinController,
            obscureText: true,
            keyboardType: TextInputType.number,
            autofocus: true,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'PIN técnico',
              errorText: _pinError,
            ),
            onSubmitted: (_) => _validarPin(),
          ),
        ],
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: _validarPin,
          child: const Text('Validar PIN'),
        ),
      ],
    );
  }
}

class _ConfiguracionTecnicaDialogState
    extends State<ConfiguracionTecnicaDialog> {
  late final TextEditingController _urlCtrl;
  late final TextEditingController _printerIpCtrl;
  late final TextEditingController _printerPortCtrl;
  late final TextEditingController _deviceCtrl;
  late final TextEditingController _inactivityCtrl;
  late final TextEditingController _caPemCtrl;
  late final TextEditingController _newPinCtrl;

  final DeviceSecurityService _security = DeviceSecurityService();
  bool _saving = false;
  bool _kioskActive = false;
  ResultadoMensaje? _feedback;

  @override
  void initState() {
    super.initState();
    final cfg = context.read<ConfigService>().config;
    _urlCtrl = TextEditingController(text: cfg.baseUrl);
    _printerIpCtrl = TextEditingController(text: cfg.printerIp);
    _printerPortCtrl = TextEditingController(text: cfg.printerPort.toString());
    _deviceCtrl = TextEditingController(text: cfg.deviceName);
    _inactivityCtrl = TextEditingController(
      text: cfg.inactivityMinutes.toString(),
    );
    _caPemCtrl = TextEditingController(text: cfg.caCertificatePem ?? '');
    _newPinCtrl = TextEditingController();
    _loadKioskState();
  }

  Future<void> _loadKioskState() async {
    final active = await _security.isInLockTaskMode();
    if (mounted) {
      setState(() => _kioskActive = active);
    }
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _printerIpCtrl.dispose();
    _printerPortCtrl.dispose();
    _deviceCtrl.dispose();
    _inactivityCtrl.dispose();
    _caPemCtrl.dispose();
    _newPinCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final url = _urlCtrl.text.trim();
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      setState(() {
        _feedback = ResultadoMensaje.error(
          'Ingrese una URL válida del servidor (ej. https://kosmos.local).',
        );
      });
      return;
    }

    final port = int.tryParse(_printerPortCtrl.text.trim());
    if (port == null || port <= 0 || port > 65535) {
      setState(() {
        _feedback = ResultadoMensaje.error('Puerto de impresora inválido.');
      });
      return;
    }

    final inactivity = int.tryParse(_inactivityCtrl.text.trim());
    if (inactivity == null || inactivity < 1 || inactivity > 240) {
      setState(() {
        _feedback = ResultadoMensaje.error(
          'El cierre por inactividad debe estar entre 1 y 240 minutos.',
        );
      });
      return;
    }

    final pem = _caPemCtrl.text.trim();
    if (pem.isNotEmpty && pem.contains('PRIVATE KEY')) {
      setState(() {
        _feedback = ResultadoMensaje.error(
          'Por seguridad, nunca almacene claves privadas en la app; use únicamente el certificado público de la CA.',
        );
      });
      return;
    }

    setState(() {
      _saving = true;
      _feedback = null;
    });

    final configService = context.read<ConfigService>();
    final connectivity = context.read<ConnectivityService>();

    await configService.saveConfig(
      AppConfig(
        baseUrl: url,
        printerIp: _printerIpCtrl.text.trim(),
        printerPort: port,
        deviceName: _deviceCtrl.text.trim().isEmpty
            ? AppConfig.defaultDeviceName
            : _deviceCtrl.text.trim(),
        inactivityMinutes: inactivity,
        caCertificatePem: pem.isEmpty ? null : pem,
      ),
    );

    final newPin = _newPinCtrl.text.trim();
    if (newPin.length >= 4) {
      await configService.updatePin(newPin);
    }

    await connectivity.checkNow();

    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'Configuración técnica',
        style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_feedback != null) ...[
                FranjaResultado(resultado: _feedback),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _urlCtrl,
                decoration: const InputDecoration(
                  labelText: 'URL del servidor Laravel',
                  hintText: 'https://kosmos.local',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _printerIpCtrl,
                      decoration: const InputDecoration(
                        labelText: 'IP impresora ZPL',
                        hintText: '192.168.1.50',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _printerPortCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Puerto TCP',
                        hintText: '9100',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _deviceCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nombre del dispositivo',
                        hintText: 'Zebra TC21 · Muelle 1',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _inactivityCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Inactividad (min)',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _caPemCtrl,
                maxLines: 4,
                style: KosmosTypography.mono(fontSize: 12.5),
                decoration: const InputDecoration(
                  labelText: 'Certificado público CA (PEM opcional)',
                  hintText: '-----BEGIN CERTIFICATE----- ...',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _newPinCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Nuevo PIN técnico (opcional, mín. 4 dígitos)',
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: KosmosColors.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: KosmosColors.border),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Modo kiosco Android (fijar pantalla)',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Requiere autorización del sistema en el dispositivo.',
                            style: TextStyle(
                              fontSize: 13,
                              color: KosmosColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: _kioskActive,
                      onChanged: (value) async {
                        final ok = value
                            ? await _security.startKioskLockTask()
                            : await _security.stopKioskLockTask();
                        if (mounted && ok) {
                          setState(() => _kioskActive = value);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        BotonGrande(
          texto: 'Guardar',
          expand: false,
          loading: _saving,
          onPressed: _save,
        ),
      ],
    );
  }
}
