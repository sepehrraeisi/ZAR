import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/features/auth/zar_biometric_unlock.dart';
import 'package:flutter_app/features/auth/zar_local_unlock_host.dart';
import 'package:flutter_app/features/auth/zar_local_unlock_sheet.dart';

void main() {
  group('ZarBiometricUnlockService lease policy', () {
    test('markLease then hasValidLease within TTL', () async {
      final store = InMemoryZarUnlockStore();
      var now = DateTime.utc(2026, 12, 9, 12, 0, 0);
      final service = ZarBiometricUnlockService(
        store: store,
        leaseTtl: const Duration(minutes: 15),
        clock: () => now,
      );
      await service.markLease(userId: 'u1', workspaceId: 'ws1');
      expect(
        await service.hasValidLease(userId: 'u1', workspaceId: 'ws1'),
        isTrue,
      );
    });

    test('expired lease is invalid', () async {
      final store = InMemoryZarUnlockStore();
      var now = DateTime.utc(2026, 12, 9, 12, 0, 0);
      final service = ZarBiometricUnlockService(
        store: store,
        leaseTtl: const Duration(minutes: 15),
        clock: () => now,
      );
      await service.markLease(userId: 'u1', workspaceId: 'ws1');
      now = now.add(const Duration(minutes: 16));
      expect(
        await service.hasValidLease(userId: 'u1', workspaceId: 'ws1'),
        isFalse,
      );
    });

    test('legacy ISO-only lease payload is rejected', () async {
      final store = InMemoryZarUnlockStore();
      final service = ZarBiometricUnlockService(store: store);
      await store.write(
        'zar_local_unlock_lease_v1_u1_ws1',
        DateTime.now().toUtc().toIso8601String(),
      );
      expect(
        await service.hasValidLease(userId: 'u1', workspaceId: 'ws1'),
        isFalse,
      );
    });

    test('workspace mismatch invalidates lease', () async {
      final store = InMemoryZarUnlockStore();
      final service = ZarBiometricUnlockService(store: store);
      await service.markLease(userId: 'u1', workspaceId: 'ws-a');
      expect(
        await service.hasValidLease(userId: 'u1', workspaceId: 'ws-b'),
        isFalse,
      );
    });

    test('invalidate clears opt-in and lease', () async {
      final store = InMemoryZarUnlockStore();
      final service = ZarBiometricUnlockService(store: store);
      await service.setOptIn(userId: 'u1', workspaceId: 'ws1', enabled: true);
      await service.markLease(userId: 'u1', workspaceId: 'ws1');
      await service.invalidate(userId: 'u1', workspaceId: 'ws1');
      expect(
        await service.isOptedIn(userId: 'u1', workspaceId: 'ws1'),
        isFalse,
      );
      expect(
        await service.hasValidLease(userId: 'u1', workspaceId: 'ws1'),
        isFalse,
      );
    });
  });

  testWidgets('valid lease skips unlock prompt and leaves child reachable',
      (tester) async {
    final store = InMemoryZarUnlockStore();
    final service = ZarBiometricUnlockService(store: store);
    await service.setOptIn(userId: 'u1', workspaceId: 'ws1', enabled: true);
    await service.markLease(userId: 'u1', workspaceId: 'ws1');

    await tester.pumpWidget(
      MaterialApp(
        home: ZarLocalUnlockHost(
          userId: 'u1',
          workspaceId: 'ws1',
          service: service,
          child: const Scaffold(body: Text('SECRET_FINANCIAL')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('باز کردن برنامه'), findsNothing);
    expect(find.text('SECRET_FINANCIAL'), findsOneWidget);
  });

  testWidgets('unlock sheet online path returns requestOnlineLogin',
      (tester) async {
    final store = InMemoryZarUnlockStore();
    final service = ZarBiometricUnlockService(store: store);
    ZarLocalUnlockSheetResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showModalBottomSheet<ZarLocalUnlockSheetResult>(
                  context: context,
                  builder: (_) => ZarLocalUnlockSheet(
                    service: service,
                    userId: 'u1',
                    workspaceId: 'ws1',
                    mode: ZarLocalUnlockSheetMode.promptUnlock,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ورود آنلاین'));
    await tester.pumpAndSettle();
    expect(result, ZarLocalUnlockSheetResult.requestOnlineLogin);
  });
}
