import 'package:apreensao_inteligente_mobile/services/auth_session_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AuthSessionService', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('saveSession and load tokens work as expected', () async {
      final service = AuthSessionService();

      await service.saveSession(
        accessToken: 'access-123',
        refreshToken: 'refresh-456',
      );

      expect(await service.loadAccessToken(), 'access-123');
      expect(await service.loadRefreshToken(), 'refresh-456');
    });

    test('clearSession removes both tokens', () async {
      final service = AuthSessionService();
      await service.saveSession(
        accessToken: 'access-xyz',
        refreshToken: 'refresh-xyz',
      );

      await service.clearSession();

      expect(await service.loadAccessToken(), isNull);
      expect(await service.loadRefreshToken(), isNull);
    });
  });
}
