import 'package:flutter_test/flutter_test.dart';
import 'package:apreensao_inteligente_mobile/config/app_config.dart';

void main() {
  test('AppConfig uses expected default API base URL', () {
    expect(AppConfig.apiBaseUrl, 'http://10.0.2.2:8000');
  });
}
