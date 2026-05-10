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
    if (!_isAuthenticated) return; // Já está deslogado ou saindo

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
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 14,
            letterSpacing: 1.2,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF9F9F9),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.grey),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.grey),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: pcdfGold, width: 2),
          ),
          contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          labelStyle: const TextStyle(color: Colors.black87, fontSize: 14),
          floatingLabelStyle: const TextStyle(color: pcdfGold),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: pcdfBlack,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: pcdfBlack,
            side: const BorderSide(color: pcdfBlack),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 0,
            textStyle: const TextStyle(
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
            ),
          ),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0xFFEEEEEE)),
          ),
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        ),
        dialogTheme: DialogThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        snackBarTheme: const SnackBarThemeData(
          elevation: 0,
          behavior: SnackBarBehavior.fixed,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
          ),
          backgroundColor: pcdfBlack,
          contentTextStyle: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.1,
          ),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: pcdfGold,
          foregroundColor: Colors.white,
          elevation: 2,
        ),
        drawerTheme: const DrawerThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
          ),
        ),
        dividerTheme: const DividerThemeData(
          thickness: 1,
          color: Color(0xFFEEEEEE),
          space: 1,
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
