import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/config/config_service.dart';
import 'core/network/api_client.dart';
import 'core/network/connectivity_service.dart';
import 'core/printing/zpl_printer_service.dart';
import 'core/scanner/feedback_service.dart';
import 'core/security/device_security_service.dart';
import 'core/security/inactivity_tracker.dart';
import 'core/security/secure_storage_service.dart';
import 'features/aforo/pages/aforos_pendientes_page.dart';
import 'features/aforo/pages/contar_bulto_page.dart';
import 'features/aforo/providers/aforo_provider.dart';
import 'features/aforo/services/aforo_service.dart';
import 'features/auth/pages/cambiar_password_page.dart';
import 'features/auth/pages/login_page.dart';
import 'features/auth/services/auth_service.dart';
import 'features/etiquetas/pages/reimprimir_page.dart';
import 'features/etiquetas/providers/etiqueta_provider.dart';
import 'features/etiquetas/services/etiqueta_service.dart';
import 'features/home/pages/inicio_page.dart';
import 'features/home/services/escaneo_service.dart';
import 'features/picking/pages/despacho_finalizado_page.dart';
import 'features/picking/pages/nota_entrega_page.dart';
import 'features/picking/pages/orden_por_bl_page.dart';
import 'features/picking/pages/ordenes_pendientes_page.dart';
import 'features/picking/providers/picking_provider.dart';
import 'features/picking/services/picking_service.dart';
import 'features/recepcion/pages/armar_pallet_page.dart';
import 'features/recepcion/pages/finalizar_recepcion_page.dart';
import 'features/recepcion/pages/recepcion_bl_page.dart';
import 'features/recepcion/pages/registrar_bulto_page.dart';
import 'features/recepcion/pages/seleccionar_bl_page.dart';
import 'features/recepcion/providers/pallet_provider.dart';
import 'features/recepcion/providers/recepcion_provider.dart';
import 'features/recepcion/services/recepcion_service.dart';
import 'features/ubicacion/pages/ubicar_page.dart';
import 'features/ubicacion/providers/ubicar_provider.dart';
import 'features/ubicacion/services/ubicar_service.dart';
import 'shared/providers/session_provider.dart';
import 'theme/app_theme.dart';

class KosmosApp extends StatefulWidget {
  const KosmosApp({
    super.key,
    this.configService,
    this.connectivityService,
    this.secureStorage,
    this.authService,
    this.escaneoService,
    this.recepcionService,
    this.etiquetaService,
    this.ubicarService,
    this.aforoService,
    this.pickingService,
    this.printerService,
    this.feedbackService,
    this.skipAutoInit = false,
  });

  final ConfigService? configService;
  final ConnectivityService? connectivityService;
  final SecureStoragePort? secureStorage;
  final AuthServicePort? authService;
  final EscaneoServicePort? escaneoService;
  final RecepcionServicePort? recepcionService;
  final EtiquetaServicePort? etiquetaService;
  final UbicarServicePort? ubicarService;
  final AforoServicePort? aforoService;
  final PickingServicePort? pickingService;
  final ZplPrinterPort? printerService;
  final FeedbackPort? feedbackService;
  final bool skipAutoInit;

  @override
  State<KosmosApp> createState() => _KosmosAppState();
}

class _KosmosAppState extends State<KosmosApp> {
  late final SecureStoragePort _secureStorage;
  late final ConfigService _configService;
  late final ConnectivityService _connectivityService;
  late final ApiClient _apiClient;
  late final FeedbackPort _feedbackService;
  late final ZplPrinterPort _printerService;

  late final AuthServicePort _authService;
  late final EscaneoServicePort _escaneoService;
  late final RecepcionServicePort _recepcionService;
  late final EtiquetaServicePort _etiquetaService;
  late final UbicarServicePort _ubicarService;
  late final AforoServicePort _aforoService;
  late final PickingServicePort _pickingService;

  late final SessionProvider _sessionProvider;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();

    _secureStorage = widget.secureStorage ?? SecureStorageService();
    _configService =
        widget.configService ?? ConfigService(secureStorage: _secureStorage);
    _connectivityService = widget.connectivityService ?? ConnectivityService();

    _apiClient = ApiClient(
      configService: _configService,
      secureStorage: _secureStorage,
      connectivityService: _connectivityService,
    );

    if (widget.connectivityService == null) {
      _connectivityService.attachServerProbe(
        () => ConnectivityService.defaultProbe(
          _apiClient.dio,
          _configService.config.normalizedBaseUrl,
        ),
      );
    }

    _feedbackService = widget.feedbackService ?? FeedbackService();
    _printerService =
        widget.printerService ?? ZplPrinterService(configService: _configService);

    _authService = widget.authService ?? AuthService(_apiClient);
    _escaneoService = widget.escaneoService ?? EscaneoService(_apiClient);
    _recepcionService = widget.recepcionService ?? RecepcionService(_apiClient);
    _etiquetaService = widget.etiquetaService ?? EtiquetaService(_apiClient);
    _ubicarService = widget.ubicarService ?? UbicarService(_apiClient);
    _aforoService = widget.aforoService ?? AforoService(_apiClient);
    _pickingService = widget.pickingService ?? PickingService(_apiClient);

    _sessionProvider = SessionProvider(
      authService: _authService,
      secureStorage: _secureStorage,
      configService: _configService,
      deviceSecurity: DeviceSecurityService(),
    );

    _apiClient.setAuthCallbacks(
      onUnauthorized: () => _sessionProvider.handleUnauthorized(),
      onPasswordTemporal: () => _sessionProvider.handlePasswordTemporal(),
      onForbidden: (msg) {
        _sessionProvider.handleForbidden(msg);
        if (_sessionProvider.isAuthenticated) {
          _router.go('/inicio');
        }
      },
    );

    _router = _buildRouter();

    if (!widget.skipAutoInit) {
      _bootstrap();
    }
  }

  Future<void> _bootstrap() async {
    await _configService.load();
    await _feedbackService.preload();
    await _connectivityService.start();
    await _sessionProvider.initialize();
  }

  GoRouter _buildRouter() {
    return GoRouter(
      initialLocation: '/splash',
      refreshListenable: _sessionProvider,
      redirect: (context, state) {
        final loc = state.matchedLocation;
        switch (_sessionProvider.status) {
          case SessionStatus.initializing:
            return loc == '/splash' ? null : '/splash';
          case SessionStatus.unauthenticated:
            return loc == '/login' ? null : '/login';
          case SessionStatus.passwordChangeRequired:
            return loc == '/cambiar-password' ? null : '/cambiar-password';
          case SessionStatus.authenticated:
            if (loc == '/login' ||
                loc == '/splash' ||
                loc == '/cambiar-password') {
              return '/inicio';
            }
            return null;
        }
      },
      routes: [
        GoRoute(
          path: '/splash',
          builder: (_, _) => const _SplashPage(),
        ),
        GoRoute(
          path: '/login',
          builder: (_, _) => const LoginPage(),
        ),
        GoRoute(
          path: '/cambiar-password',
          builder: (_, _) => const CambiarPasswordPage(obligatorio: true),
        ),
        GoRoute(
          path: '/cambiar-clave',
          builder: (_, _) => const CambiarPasswordPage(obligatorio: false),
        ),
        GoRoute(
          path: '/inicio',
          builder: (_, _) => const InicioPage(),
        ),
        GoRoute(
          path: '/recepcion',
          builder: (_, _) => const SeleccionarBlPage(),
        ),
        GoRoute(
          path: '/recepcion/:blId',
          builder: (_, state) {
            final blId = int.parse(state.pathParameters['blId']!);
            return RecepcionBlPage(blId: blId);
          },
        ),
        GoRoute(
          path: '/recepcion/:blId/nuevo-bulto',
          builder: (_, state) {
            final blId = int.parse(state.pathParameters['blId']!);
            return RegistrarBultoPage(blId: blId);
          },
        ),
        GoRoute(
          path: '/recepcion/:blId/pallet',
          builder: (_, state) {
            final blId = int.parse(state.pathParameters['blId']!);
            final codigo = state.uri.queryParameters['codigo'];
            return ArmarPalletPage(blId: blId, codigoInicial: codigo);
          },
        ),
        GoRoute(
          path: '/recepcion/:blId/finalizar',
          builder: (_, state) {
            final blId = int.parse(state.pathParameters['blId']!);
            return FinalizarRecepcionPage(blId: blId);
          },
        ),
        GoRoute(
          path: '/etiquetas/reimprimir',
          builder: (_, state) => ReimprimirPage(
            codigoInicial: state.uri.queryParameters['codigo'],
          ),
        ),
        GoRoute(
          path: '/ubicar',
          builder: (_, state) => UbicarPage(
            codigoInicial: state.uri.queryParameters['codigo'],
          ),
        ),
        GoRoute(
          path: '/aforos',
          builder: (_, _) => const AforosPendientesPage(),
        ),
        GoRoute(
          path: '/aforos/:aforoId',
          builder: (_, state) {
            final id = int.parse(state.pathParameters['aforoId']!);
            return ContarBultoPage(aforoId: id);
          },
        ),
        GoRoute(
          path: '/picking',
          builder: (_, _) => const OrdenesPendientesPage(),
        ),
        GoRoute(
          path: '/picking/:ordenId',
          builder: (_, state) {
            final id = int.parse(state.pathParameters['ordenId']!);
            return OrdenPorBlPage(ordenId: id);
          },
        ),
        GoRoute(
          path: '/picking/:ordenId/finalizado',
          builder: (_, state) {
            final id = int.parse(state.pathParameters['ordenId']!);
            return DespachoFinalizadoPage(ordenId: id);
          },
        ),
        GoRoute(
          path: '/picking/:ordenId/nota',
          builder: (_, state) {
            final id = int.parse(state.pathParameters['ordenId']!);
            return NotaEntregaPage(ordenId: id);
          },
        ),
      ],
    );
  }

  @override
  void dispose() {
    _apiClient.dispose();
    _sessionProvider.dispose();
    _connectivityService.dispose();
    _feedbackService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ConfigService>.value(value: _configService),
        ChangeNotifierProvider<ConnectivityService>.value(
          value: _connectivityService,
        ),
        ChangeNotifierProvider<SessionProvider>.value(value: _sessionProvider),
        Provider<FeedbackPort>.value(value: _feedbackService),
        Provider<ZplPrinterPort>.value(value: _printerService),
        Provider<EscaneoServicePort>.value(value: _escaneoService),
        Provider<RecepcionServicePort>.value(value: _recepcionService),
        Provider<EtiquetaServicePort>.value(value: _etiquetaService),
        Provider<UbicarServicePort>.value(value: _ubicarService),
        Provider<AforoServicePort>.value(value: _aforoService),
        Provider<PickingServicePort>.value(value: _pickingService),
        ChangeNotifierProvider<RecepcionProvider>(
          create: (_) => RecepcionProvider(
            service: _recepcionService,
            printer: _printerService,
            feedback: _feedbackService,
          ),
        ),
        ChangeNotifierProvider<PalletProvider>(
          create: (_) => PalletProvider(
            service: _recepcionService,
            printer: _printerService,
            feedback: _feedbackService,
          ),
        ),
        ChangeNotifierProvider<EtiquetaProvider>(
          create: (_) => EtiquetaProvider(
            etiquetaService: _etiquetaService,
            escaneoService: _escaneoService,
            printer: _printerService,
            feedback: _feedbackService,
          ),
        ),
        ChangeNotifierProvider<UbicarProvider>(
          create: (_) => UbicarProvider(
            ubicarService: _ubicarService,
            escaneoService: _escaneoService,
            recepcionService: _recepcionService,
            feedback: _feedbackService,
          ),
        ),
        ChangeNotifierProvider<AforoProvider>(
          create: (_) => AforoProvider(
            service: _aforoService,
            printer: _printerService,
            feedback: _feedbackService,
          ),
        ),
        ChangeNotifierProvider<PickingProvider>(
          create: (_) => PickingProvider(
            service: _pickingService,
            feedback: _feedbackService,
          ),
        ),
      ],
      child: InactivityDetector(
        tracker: _sessionProvider.inactivityTracker,
        child: MaterialApp.router(
          title: 'Kosmos WMS',
          debugShowCheckedModeBanner: false,
          theme: KosmosTheme.build(),
          routerConfig: _router,
        ),
      ),
    );
  }
}

class _SplashPage extends StatelessWidget {
  const _SplashPage();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: KosmosColors.headerDark,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'KOSMOS',
              style: TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.8,
              ),
            ),
            SizedBox(height: 16),
            CircularProgressIndicator(color: Colors.white),
          ],
        ),
      ),
    );
  }
}
