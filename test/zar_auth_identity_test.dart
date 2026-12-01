import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/features/auth/zar_auth_identity.dart';

void main() {
  test('normalizes Iranian phone forms', () {
    expect(zarNormalizePhoneDigits('09122117612'), '989122117612');
    expect(zarNormalizePhoneDigits('+98 912 211 7612'), '989122117612');
    expect(zarNormalizePhoneDigits('9122117612'), '989122117612');
  });

  test('builds synthetic phone auth email', () {
    expect(
      zarPhoneAuthEmail('09122117612'),
      'p989122117612@$zarPhoneIdentityDomain',
    );
    expect(
      zarIsSyntheticPhoneEmail('p989122117612@$zarPhoneIdentityDomain'),
      isTrue,
    );
  });

  test('masks email and phone', () {
    expect(zarMaskEmail('sepehr.raeisi@gmail.com'), 'sep***@gmail.com');
    expect(zarMaskPhone('09384556010'), '******6010');
  });

  test('resolveAuthIdentity picks phone or email', () {
    final phone = zarResolveAuthIdentity('09120000000');
    expect(phone.usedPhone, isTrue);
    expect(phone.identity, startsWith('p98'));

    final email = zarResolveAuthIdentity('Owner@Example.com');
    expect(email.usedPhone, isFalse);
    expect(email.identity, 'owner@example.com');
  });
}
