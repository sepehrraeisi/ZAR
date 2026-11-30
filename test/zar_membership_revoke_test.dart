import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_workspace_membership.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('membership denied detects workspace-member 403', () {
    expect(
      zarIsMembershipDenied(
        const ZarPocketBaseException(
          'Not a workspace member.',
          statusCode: 403,
        ),
      ),
      isTrue,
    );
    expect(
      zarIsMembershipDenied(
        const ZarPocketBaseException('other', statusCode: 403),
      ),
      isFalse,
    );
    expect(
      zarIsMembershipDenied(
        const ZarPocketBaseException(
          'Not a workspace member.',
          statusCode: 401,
        ),
      ),
      isFalse,
    );
  });

  test('zarThrowIfMembershipDenied upgrades to revoked exception', () {
    expect(
      () => zarThrowIfMembershipDenied(
        const ZarPocketBaseException(
          'Not a workspace member.',
          statusCode: 403,
        ),
      ),
      throwsA(isA<ZarMembershipRevokedException>()),
    );
  });
}
