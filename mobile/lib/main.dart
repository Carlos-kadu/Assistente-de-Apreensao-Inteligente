import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'config/app_config.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'services/api_client.dart';
import 'services/auth_session_service.dart';

void main() {
  runApp(const ApreensaoInteligenteApp());
}

class ApreensaoInteligenteApp extends StatefulWidget {
  const ApreensaoInteligenteApp({super.key});

  @override
  State<ApreensaoInteligenteApp> createState() => _ApreensaoInteligenteAppState();
}

class _ApreensaoInteligenteAppState extends State<ApreensaoInteligenteApp> {
  late final ApiClient _apiClient;
  final AuthSessionService _authSessionService = AuthSessionService();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  bool _isLoadingSession = true;
  bool _isAuthenticated = false;

  @override
  void initState() {
    super.initState();
    _apiClient = ApiClient(
      baseUrl: AppConfig.apiBaseUrl,
      authSessionService: _authSessionService,
      onUnauthorized: _logout,
    );
    _loadSession();
  }

  Future<void> _loadSession() async {
    final accessToken = await _authSessionService.loadAccessToken();
    if (!mounted) return;

    _apiClient.setAccessToken(accessToken);
    setState(() {
      _isAuthenticated = accessToken != null && accessToken.isNotEmpty;
      _isLoadingSession = false;
    });
  }

  Future<void> _handleLoginSuccess({required String accessToken, required String refreshToken}) async {
    await _authSessionService.saveSession(
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
    if (!mounted) return;

    _apiClient.setAccessToken(accessToken);
    setState(() => _isAuthenticated = true);
  }

  Future<void> _logout() async {
    // 1. Limpa o token no ApiClient IMEDIATAMENTE para parar requisições em paralelo
    _apiClient.setAccessToken(null);

    // 2. Limpa o armazenamento persistente
    await _authSessionService.clearSession();

    if (!mounted) return;

    // 3. Atualiza o estado para que o build() mude para o LoginScreen
    setState(() {
      _isAuthenticated = false;
    });

    // 4. Mata todas as rotas e volta para a raiz limpa
    _navigatorKey.currentState?.pushNamedAndRemoveUntil('/', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);
    const pcdfBlack = Color(0xFF0D0D0D);

    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'DIFRAUDES/CORF/PCDF',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('pt', 'BR'),
      ],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: pcdfGold,
          brightness: Brightness.light,
          primary: pcdfGold,
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(
          backgroundColor: pcdfBlack,
          foregroundColor: Colors.white,
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Colors.grey),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: pcdfGold, width: 2),
          ),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: pcdfGold,
          foregroundColor: Colors.white,
        ),
      ),
      // Definimos rotas para que o pushNamedAndRemoveUntil('/') funcione
      routes: {
        '/': (context) => _isLoadingSession
            ? const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              )
            : _isAuthenticated
                ? HomeScreen(
                    apiClient: _apiClient,
                    onLogout: _logout,
                  )
                : LoginScreen(
                    apiClient: _apiClient,
                    onLoginSuccess: _handleLoginSuccess,
                  ),
      },
    );
  }
}
