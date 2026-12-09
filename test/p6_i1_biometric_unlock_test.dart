import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/features/auth/zar_biometric_unlock.dart';

void main() {
  group('ZarLocalUnlockOutcome', () {
    test('fail-closed outcomes are distinct from success', () {
      expect(ZarLocalUnlockOutcome.values.contains(ZarLocalUnlockOutcome.success),
          isTrue);
      expect(ZarLocalUnlockOutcome.canceled != ZarLocalUnlockOutcome.success,
          isTrue);
      expect(ZarLocalUnlockOutcome.unavailable != ZarLocalUnlockOutcome.success,
          isTrue);
      expect(ZarLocalUnlockOutcome.failed != ZarLocalUnlockOutcome.success,
          isTrue);
    });
  });

  test('service constructs without claiming hardware', () {
    final service = ZarBiometricUnlockService();
    expect(service, isA<ZarBiometricUnlockService>());
  });
}
