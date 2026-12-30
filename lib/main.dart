import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'data/local/zar_local_repository.dart';
import 'data/local/zar_unified_local_open.dart';
import 'data/pocketbase/zar_pocketbase_client.dart';
import 'domain/accounting/zar_accounting_feature_flags.dart';
import 'features/auth/firebase_auth_service.dart';
import 'features/auth/zar_auth_gate.dart';
import 'features/auth/zar_cloud_shell.dart';
import 'features/auth/zar_pocketbase_auth_service.dart';
import 'features/backup/backup_screen.dart';
import 'features/notifications/native_notification_runtime.dart';
import 'repository_phase_a2_app_v2.dart';

export 'app_core.dart';

/// Production entrypoint for ZAR+ — local-first by default.
///
/// Three startup modes, picked by dart-defines:
///
/// 1. Default: Drift/SQLite persistence, no network at all.
/// 2. `--dart-define=ZAR_SERVER_URL=https://...`: self-hosted PocketBase
///    server — email/password sign-in plus the cloud-backed repository. The
///    supported multi-device path (see server/README.md).
/// 3. `--dart-define=ZAR_USE_FIREBASE=true`: Firebase Auth gate (requires the
///    Firebase project configuration; data stays local until the Firestore
///    repository lands).
///
/// Lab-only Accounting Core (never production release):
/// `--dart-define=ZAR_ACCOUNTING_FOUNDATION_LAB=true` enables foundation in
/// debug/profile only. Release builds ignore the flag.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ZarNativeNotificationRuntime.instance.install();

  const labAccounting = bool.fromEnvironment('ZAR_ACCOUNTING_FOUNDATION_LAB');
  if (labAccounting && !kReleaseMode) {
    ZarAccountingFeatureFlags.enableLiveIntegrationLab();
    ZarAccountingFeatureFlags.bankPosCheckFinancialPostingEnabled = true;
    ZarAccountingFeatureFlags.manufacturedPurchaseReceiveEnabled = true;
    ZarAccountingFeatureFlags.manufacturedSaleReturnsEnabled = true;
    ZarAccountingFeatureFlags.manufacturedWageDiscountPostingEnabled = true;
    ZarAccountingFeatureFlags.stocktakeCaptureEnabled = true;
    ZarAccountingFeatureFlags.fxArConversionSettlementEnabled = true;
  }

  const serverUrl = String.fromEnvironment('ZAR_SERVER_URL');
  if (serverUrl.isNotEmpty) {
    final client = ZarPocketBaseClient(baseUrl: serverUrl);
    final auth = ZarPocketBaseAuthService(client: client);
    await auth.restoreSession();
    final unified = await openZarUnifiedLocalForDevice();
    // Lab PB has no Melipayamak — email/password only. Commercial SMS path
    // stays wired whenever this lab flag is off (including release).
    final labEmailOnly = labAccounting && !kReleaseMode;
    // Optional lab-only auto sign-in (debug dart-defines). Never used in
    // commercial builds; empty defines are a no-op.
    if (labEmailOnly && auth.currentUser == null) {
      const labEmail = String.fromEnvironment('ZAR_LAB_EMAIL');
      const labPassword = String.fromEnvironment('ZAR_LAB_PASSWORD');
      if (labEmail.isNotEmpty && labPassword.isNotEmpty) {
        try {
          await auth.signIn(email: labEmail, password: labPassword);
        } catch (error, stack) {
          debugPrint('Lab auto sign-in failed: $error\n$stack');
        }
      }
    }
    runApp(
      ZarAuthGate(
        auth: auth,
        enablePhoneOtp: !labEmailOnly,
        child: ZarCloudShell(
          auth: auth,
          client: client,
          localDatabase: unified.local,
          accountingDb: unified.accounting,
        ),
      ),
    );
    return;
  }

  const useFirebase = bool.fromEnvironment('ZAR_USE_FIREBASE');
  if (useFirebase) {
    await Firebase.initializeApp();
    final fbAuth = FirebaseAuthService();
    final unified = await openZarUnifiedLocalForDevice();
    runApp(
      ZarAuthGate(
        auth: fbAuth,
        child: RepositoryZarPlusAppV2(
          repository: ZarLocalRepository(unified.local),
          accountingDb: unified.accounting,
          account: ZarAccountSection(
            email: fbAuth.currentUser?.email ?? '',
            userId: fbAuth.currentUser?.uid,
            onSignOut: fbAuth.signOut,
          ),
        ),
      ),
    );
    return;
  }

  final unified = await openZarUnifiedLocalForDevice();
  final repository = ZarLocalRepository(unified.local);
  await repository.ensureReady();
  runApp(
    RepositoryZarPlusAppV2(
      repository: repository,
      accountingDb: unified.accounting,
    ),
  );
}
