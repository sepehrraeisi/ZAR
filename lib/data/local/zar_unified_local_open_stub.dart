import 'zar_local_database.dart';
import 'zar_local_db_encryption.dart';
import 'zar_local_db_key_store.dart';
import 'zar_unified_local_bundle.dart';

/// Web/CI preview: Drift-only local DB, no FFI accounting connection.
Future<ZarUnifiedLocalBundle> openZarUnifiedLocalForDevice({
  ZarLocalDbKeyStore? keyStore,
  bool forcePlaintext = false,
}) async {
  final executor = await openZarLocalQueryExecutor(
    keyStore: keyStore,
    forcePlaintext: true,
  );
  final local = ZarLocalDatabase(executor);
  await local.ensureReady();
  await zarMaybeWriteEncryptionDiagForDevice(forcePlaintext: true);
  return ZarUnifiedLocalBundle(local: local, accounting: null);
}
