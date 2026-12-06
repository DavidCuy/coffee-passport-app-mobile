import 'package:flutter/material.dart';

import 'core/auth/auth_bootstrap.dart';
import 'core/auth/auth_repository.dart';
import 'features/auth/presentation/auth_flow.dart';
import 'core/config/env.dart';
import 'core/network/api_client.dart';
import 'features/diary/data/repositories/diary_repository_impl.dart';
import 'features/diary/domain/repositories/diary_repository.dart';
import 'features/diary/presentation/screens/diary_screen.dart';
import 'features/lab/data/repositories/coffee_repository_impl.dart';
import 'features/lab/data/repositories/recipe_repository_impl.dart';
import 'features/lab/domain/repositories/coffee_repository.dart';
import 'features/lab/domain/repositories/recipe_repository.dart';
import 'features/lab/presentation/screens/lab_screen.dart';
import 'features/passport/data/repositories/passport_repository_impl.dart';
import 'features/passport/domain/repositories/passport_repository.dart';
import 'features/passport/presentation/screens/passport_screen.dart';
import 'features/passport/presentation/widgets/stamp_tile.dart'
    show PassportColors;
import 'features/scan/data/repositories/scan_repository_impl.dart';
import 'features/scan/domain/repositories/scan_repository.dart';
import 'features/scan/presentation/screens/scan_screen.dart';
import 'features/shop_directory/data/repositories/favorite_repository_impl.dart';
import 'features/shop_directory/data/repositories/shop_repository_impl.dart';
import 'features/shop_directory/data/repositories/shop_review_repository_impl.dart';
import 'features/shop_directory/domain/repositories/favorite_repository.dart';
import 'features/shop_directory/domain/repositories/shop_repository.dart';
import 'features/shop_directory/domain/repositories/shop_review_repository.dart';
import 'features/shop_directory/presentation/screens/shop_directory_screen.dart';

void main() {
  runApp(const CoffeePassportApp());
}

/// Punto de entrada de la app.
///
/// La composición de dependencias sigue siendo manual y explícita (sin
/// get_it/riverpod todavía, ver `ARCHITECTURE.md`): se arma un único
/// [AuthRepository] y un único [ApiClient] compartido (`core/network`)
/// que se inyecta en los repositorios reales de cada feature.
///
/// Modo `dev-bypass` (solo `--dart-define=AUTH_MODE=dev-bypass`, nunca en
/// release): entra directo a la app. Modo `cognito`: sin sesión guardada
/// muestra el flujo de acceso (`AuthFlow`); si la sesión expira en cualquier
/// llamada, `ApiClient.onSessionExpired` devuelve al login con un aviso.
class CoffeePassportApp extends StatelessWidget {
  const CoffeePassportApp({super.key, this.authRepository});

  /// Inyectable en tests; por defecto se crea según `Env.authMode`.
  final AuthRepository? authRepository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pasaporte Café',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: PassportColors.primary,
          primary: PassportColors.primary,
        ),
        scaffoldBackgroundColor: PassportColors.background,
        useMaterial3: true,
      ),
      home: _AppRoot(injected: authRepository),
    );
  }
}

class _AppRoot extends StatefulWidget {
  const _AppRoot({this.injected});

  final AuthRepository? injected;

  @override
  State<_AppRoot> createState() => _AppRootState();
}

enum _AuthStatus { loading, signedOut, signedIn }

class _AppRootState extends State<_AppRoot> {
  AuthRepository? _auth;
  Object? _configError;
  _AuthStatus _status = _AuthStatus.loading;
  bool _sessionExpired = false;

  @override
  void initState() {
    super.initState();
    try {
      _auth = widget.injected ?? createAuthRepository();
    } on StateError catch (e) {
      // Falta configuración de Cognito (--dart-define).
      _configError = e;
      return;
    }
    _resolveInitialSession();
  }

  Future<void> _resolveInitialSession() async {
    // dev-bypass entra directo: las suites E2E no esperan pantalla de acceso.
    if (Env.authMode == Env.modeDevBypass) {
      _status = _AuthStatus.signedIn;
      return;
    }
    String? token;
    try {
      token = await _auth!.currentAccessToken();
    } on Object {
      token = null;
    }
    if (!mounted) return;
    setState(
      () => _status = token == null
          ? _AuthStatus.signedOut
          : _AuthStatus.signedIn,
    );
  }

  /// Punto único al que llega `SessionExpiredException` (vía
  /// `ApiClient.onSessionExpired`): limpia la sesión y vuelve al login.
  Future<void> _handleSessionExpired() async {
    if (_status != _AuthStatus.signedIn) return;
    _status = _AuthStatus.signedOut; // evita doble disparo
    try {
      await _auth!.signOut();
    } on Object {
      // Igual se vuelve al login.
    }
    if (!mounted) return;
    setState(() => _sessionExpired = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_configError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              '${_configError!}',
              key: const Key('config_error'),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    final auth = _auth!;
    switch (_status) {
      case _AuthStatus.loading:
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case _AuthStatus.signedOut:
        return AuthFlow(
          // Key por expiración: reinicia el flujo con el aviso.
          key: ValueKey('auth_flow_$_sessionExpired'),
          authRepository: auth,
          notice: _sessionExpired
              ? 'Tu sesión expiró. Inicia sesión de nuevo.'
              : null,
          noticeKey: _sessionExpired
              ? const Key('auth_session_expired_notice')
              : const Key('auth_notice'),
          onAuthenticated: () => setState(() {
            _sessionExpired = false;
            _status = _AuthStatus.signedIn;
          }),
        );
      case _AuthStatus.signedIn:
        return _HomeTabs(
          authRepository: auth,
          onSessionExpired: _handleSessionExpired,
        );
    }
  }
}

/// Navegación mínima entre las pantallas reales construidas hasta
/// ahora (Pasaporte, Escanear, Cafeterías, Diario de cata,
/// Laboratorio). No es una feature en sí — es sólo el andamiaje de
/// navegación necesario para poder probarlas todas desde un solo
/// build.
class _HomeTabs extends StatefulWidget {
  const _HomeTabs({required this.authRepository, this.onSessionExpired});

  final AuthRepository authRepository;
  final VoidCallback? onSessionExpired;

  @override
  State<_HomeTabs> createState() => _HomeTabsState();
}

class _HomeTabsState extends State<_HomeTabs> {
  late final ApiClient _apiClient = ApiClient(
    authRepository: widget.authRepository,
    onSessionExpired: widget.onSessionExpired,
  );
  late final PassportRepository _passportRepository = PassportRepositoryImpl(
    apiClient: _apiClient,
  );
  late final ScanRepository _scanRepository = ScanRepositoryImpl(
    apiClient: _apiClient,
  );
  late final ShopRepository _shopRepository = ShopRepositoryImpl(
    apiClient: _apiClient,
  );
  late final FavoriteRepository _favoriteRepository = FavoriteRepositoryImpl(
    apiClient: _apiClient,
  );
  late final ShopReviewRepository _shopReviewRepository =
      ShopReviewRepositoryImpl(apiClient: _apiClient);
  late final DiaryRepository _diaryRepository = DiaryRepositoryImpl(
    apiClient: _apiClient,
  );
  late final CoffeeRepository _coffeeRepository = CoffeeRepositoryImpl(
    apiClient: _apiClient,
  );
  late final RecipeRepository _recipeRepository = RecipeRepositoryImpl(
    apiClient: _apiClient,
  );

  int _index = 0;

  @override
  void dispose() {
    _apiClient.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      PassportScreen(repository: _passportRepository),
      ScanScreen(repository: _scanRepository),
      ShopDirectoryScreen(
        shopRepository: _shopRepository,
        favoriteRepository: _favoriteRepository,
        shopReviewRepository: _shopReviewRepository,
      ),
      DiaryScreen(
        diaryRepository: _diaryRepository,
        shopRepository: _shopRepository,
      ),
      LabScreen(
        coffeeRepository: _coffeeRepository,
        recipeRepository: _recipeRepository,
      ),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        backgroundColor: PassportColors.surface,
        // Keys estables para QA (Patrol/integration_test): navegar entre
        // pantallas sin depender del texto/idioma del label.
        destinations: const [
          NavigationDestination(
            key: Key('nav_passport_tab'),
            icon: Icon(Icons.badge_outlined),
            selectedIcon: Icon(Icons.badge),
            label: 'Pasaporte',
          ),
          NavigationDestination(
            key: Key('nav_scan_tab'),
            icon: Icon(Icons.qr_code_scanner_outlined),
            selectedIcon: Icon(Icons.qr_code_scanner),
            label: 'Escanear',
          ),
          NavigationDestination(
            key: Key('nav_shops_tab'),
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
            label: 'Cafeterías',
          ),
          NavigationDestination(
            key: Key('nav_diary_tab'),
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'Diario',
          ),
          NavigationDestination(
            key: Key('nav_lab_tab'),
            icon: Icon(Icons.science_outlined),
            selectedIcon: Icon(Icons.science),
            label: 'Laboratorio',
          ),
        ],
      ),
    );
  }
}
