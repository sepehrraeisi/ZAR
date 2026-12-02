import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:flutter_app/data/local/zar_local_database.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/features/auth/zar_auth_service.dart';
import 'package:flutter_app/features/auth/zar_cloud_shell.dart';
import 'package:flutter_app/features/auth/zar_token_store.dart';
import 'package:flutter_app/features/auth/zar_workspace_pin_store.dart';

class _MemoryTokenStore implements ZarTokenStore {
  final map = <String, String>{};

  @override
  Future<String?> read(String key) async => map[key];

  @override
  Future<void> write(String key, String value) async => map[key] = value;

  @override
  Future<void> delete(String key) async => map.remove(key);
}

class _FakeAuthService implements ZarAuthService {
  final controller = ZarAuthStateController();

  @override
  ZarAuthUser? get currentUser => controller.current;

  @override
  Stream<ZarAuthUser?> get authStateChanges => controller.stream;

  @override
  Future<ZarAuthUser> signIn({
    required String email,
    required String password,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<ZarAuthUser> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> requestPhoneOtp(String phone) async {}

  @override
  Future<ZarAuthUser> verifyPhoneOtp(
    String phone,
    String code, {
    String? displayName,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<void> signOut() async {
    controller.current = null;
  }
}

ZarPocketBaseClient _client(http.Client transport) => ZarPocketBaseClient(
  baseUrl: 'https://pb.invalid',
  client: transport,
  requireHttps: true,
);

ZarLocalDatabase _memoryDb() => ZarLocalDatabase(NativeDatabase.memory());

void main() {
  group('ZarPocketBaseWorkspaceBootstrapper', () {
    test('returns existing workspace from the user record', () async {
      final tokens = _MemoryTokenStore();
      final bootstrapper = ZarPocketBaseWorkspaceBootstrapper(
        pinStore: ZarWorkspacePinStore(tokenStore: tokens),
      );
      final client = _client(
        MockClient((request) async {
          expect(
            request.url.path,
            '/api/collections/users/records/u1',
          );
          return http.Response(
            jsonEncode({'id': 'u1', 'workspace': 'ws-existing'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final result = await bootstrapper.resolveFor(
        const ZarAuthUser(uid: 'u1', email: 'a@b.test'),
        client,
      );

      expect(result.workspaceId, 'ws-existing');
      expect(result.fromPin, isFalse);
      expect(await tokens.read(ZarWorkspacePinStore.workspaceKey), 'ws-existing');
    });

    test('bootstraps when workspace is missing', () async {
      final paths = <String>[];
      final bootstrapper = ZarPocketBaseWorkspaceBootstrapper(
        pinStore: ZarWorkspacePinStore(tokenStore: _MemoryTokenStore()),
      );
      final client = _client(
        MockClient((request) async {
          paths.add('${request.method} ${request.url.path}');
          if (request.url.path == '/api/collections/users/records/u1') {
            return http.Response(
              jsonEncode({'id': 'u1', 'workspace': ''}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/zar/bootstrap/workspace') {
            expect(request.method, 'POST');
            return http.Response(
              jsonEncode({'workspaceId': 'wsu1'}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('unexpected', 500);
        }),
      );

      final result = await bootstrapper.resolveFor(
        const ZarAuthUser(uid: 'u1', email: 'a@b.test'),
        client,
      );

      expect(result.workspaceId, 'wsu1');
      expect(paths, [
        'GET /api/collections/users/records/u1',
        'POST /api/zar/bootstrap/workspace',
      ]);
    });

    test('bootstraps when workspace field is absent', () async {
      final bootstrapper = ZarPocketBaseWorkspaceBootstrapper(
        pinStore: ZarWorkspacePinStore(tokenStore: _MemoryTokenStore()),
      );
      final client = _client(
        MockClient((request) async {
          if (request.url.path.endsWith('/users/records/u2')) {
            return http.Response(
              jsonEncode({'id': 'u2'}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({'workspaceId': 'wsu2'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final result = await bootstrapper.resolveFor(
        const ZarAuthUser(uid: 'u2', email: 'b@b.test'),
        client,
      );
      expect(result.workspaceId, 'wsu2');
    });

    test('throws when bootstrap response omits workspaceId', () async {
      final bootstrapper = ZarPocketBaseWorkspaceBootstrapper(
        pinStore: ZarWorkspacePinStore(tokenStore: _MemoryTokenStore()),
      );
      final client = _client(
        MockClient((request) async {
          if (request.url.path.endsWith('/users/records/u3')) {
            return http.Response(
              jsonEncode({'id': 'u3'}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({'ok': true}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      expect(
        () => bootstrapper.resolveFor(
          const ZarAuthUser(uid: 'u3', email: 'c@b.test'),
          client,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('falls back to pinned workspace when transport fails', () async {
      final tokens = _MemoryTokenStore();
      await tokens.write(ZarWorkspacePinStore.workspaceKey, 'ws-pinned');
      final bootstrapper = ZarPocketBaseWorkspaceBootstrapper(
        pinStore: ZarWorkspacePinStore(tokenStore: tokens),
      );
      final client = _client(
        MockClient((_) async => throw http.ClientException('offline')),
      );

      final result = await bootstrapper.resolveFor(
        const ZarAuthUser(uid: 'u1', email: 'a@b.test'),
        client,
      );
      expect(result.workspaceId, 'ws-pinned');
      expect(result.fromPin, isTrue);
    });
  });

  group('ZarCloudShell widget', () {
    testWidgets('signed-out renders nothing', (tester) async {
      final auth = _FakeAuthService();
      final db = _memoryDb();
      addTearDown(db.close);
      await tester.pumpWidget(
        MaterialApp(
          home: ZarCloudShell(
            auth: auth,
            client: _client(MockClient((_) async => http.Response('{}', 200))),
            localDatabase: db,
            tokenStore: _MemoryTokenStore(),
          ),
        ),
      );
      expect(find.byType(SizedBox), findsWidgets);
      expect(find.byType(CupertinoActivityIndicator), findsNothing);
      expect(find.textContaining('اتصال به سرور'), findsNothing);
    });

    testWidgets('bootstrap failure without pin shows recovery message', (
      tester,
    ) async {
      final auth = _FakeAuthService()
        ..controller.current = const ZarAuthUser(
          uid: 'u1',
          email: 'user@example.test',
        );
      final client = _client(
        MockClient(
          (_) async => http.Response(
            jsonEncode({'message': 'down'}),
            503,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );
      final db = _memoryDb();
      addTearDown(db.close);

      await tester.pumpWidget(
        MaterialApp(
          home: ZarCloudShell(
            auth: auth,
            client: client,
            localDatabase: db,
            tokenStore: _MemoryTokenStore(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.textContaining('نسخهٔ محلی آماده‌ای هم نیست'), findsOneWidget);
      expect(find.text('تلاش دوباره'), findsOneWidget);
    });

    testWidgets(
      'bootstrap failure scaffold is self-sufficient without MaterialApp',
      (tester) async {
        // Mirrors production: ZarAuthGate mounts ZarCloudShell without an
        // outer MaterialApp while signed-in (MaterialApp starts inside
        // RepositoryZarPlusAppV2 after a successful mount).
        final auth = _FakeAuthService()
          ..controller.current = const ZarAuthUser(
            uid: 'u1',
            email: 'user@example.test',
          );
        var attempts = 0;
        final client = _client(
          MockClient(
            (_) async {
              attempts += 1;
              return http.Response(
                jsonEncode({'message': 'down'}),
                503,
                headers: {'content-type': 'application/json'},
              );
            },
          ),
        );
        final db = _memoryDb();
        addTearDown(db.close);

        await tester.pumpWidget(
          ZarCloudShell(
            auth: auth,
            client: client,
            localDatabase: db,
            tokenStore: _MemoryTokenStore(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(tester.takeException(), isNull);
        expect(
          find.textContaining('نسخهٔ محلی آماده‌ای هم نیست'),
          findsOneWidget,
        );
        expect(find.text('تلاش دوباره'), findsOneWidget);
        expect(attempts, greaterThanOrEqualTo(1));

        await tester.tap(find.text('تلاش دوباره'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        expect(find.text('تلاش دوباره'), findsOneWidget);
        expect(attempts, greaterThanOrEqualTo(2));
      },
    );

    testWidgets('shows loading indicator while bootstrap is pending', (
      tester,
    ) async {
      final auth = _FakeAuthService()
        ..controller.current = const ZarAuthUser(
          uid: 'u1',
          email: 'user@example.test',
        );
      final gate = Completer<http.Response>();
      final client = _client(MockClient((_) => gate.future));
      final db = _memoryDb();
      addTearDown(db.close);

      await tester.pumpWidget(
        MaterialApp(
          home: ZarCloudShell(
            auth: auth,
            client: client,
            localDatabase: db,
            tokenStore: _MemoryTokenStore(),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(CupertinoActivityIndicator), findsOneWidget);

      gate.complete(
        http.Response(
          jsonEncode({'id': 'u1', 'workspace': 'ws1'}),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
    });
  });
}
