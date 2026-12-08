import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import 'zar_accounting_ddl.dart';
import 'zar_accounting_sqlite.dart';
import 'zar_local_database.dart';
import 'zar_local_db_encryption.dart';
import 'zar_local_db_key_store.dart';
import 'zar_unified_local_bundle.dart';

/// Opens one shared SQLite file for Drift ops + zar_acct_* (P4 persistent shell).
///
/// Replaces the temporary [ZarAccountingSqlite.memory] shell path. Encrypted
/// Android release builds use the same Keystore path as the legacy opener.
Future<ZarUnifiedLocalBundle> openZarUnifiedLocalForDevice({
  ZarLocalDbKeyStore? keyStore,
  bool forcePlaintext = false,
}) async {
  final useEncryption =
      !forcePlaintext &&
      !kIsWeb &&
      !kDebugMode &&
      Platform.isAndroid;

  final docs = await getApplicationDocumentsDirectory();
  final sep = Platform.pathSeparator;

  late final Database raw;
  if (!useEncryption) {
    final path = '${docs.path}${sep}zar_plus_local.sqlite';
    raw = sqlite3.open(path);
  } else {
    final passphrase =
        await (keyStore ?? ZarLocalDbKeyStore()).ensurePassphrase();
    final plaintextPath = '${docs.path}${sep}zar_plus_local.sqlite';
    final encryptedPath = '${docs.path}${sep}zar_plus_local_enc.sqlite';
    await zarMigratePlaintextToEncrypted(
      plaintextPath: plaintextPath,
      encryptedPath: encryptedPath,
      passphrase: passphrase,
    );
    final escapedKey = zarEscapeSqlString(passphrase);
    raw = sqlite3.open(encryptedPath);
    if (!zarHasCipher(raw)) {
      raw.dispose();
      throw StateError(
        'SQLite3MultipleCiphers is not available; cannot open encrypted DB.',
      );
    }
    raw.execute("PRAGMA key = '$escapedKey'");
  }

  raw.execute('PRAGMA foreign_keys = ON');
  final local = ZarLocalDatabase(NativeDatabase.opened(raw));
  await local.ensureReady();
  await zarMaybeWriteEncryptionDiagForDevice(forcePlaintext: forcePlaintext);

  // Drift migrations already apply accounting DDL; re-run idempotent statements.
  for (final sql in ZarAccountingDdl.statements) {
    raw.execute(sql);
  }

  final accounting = ZarAccountingSqlite.fromSharedDatabase(
    raw,
    local: local,
    ownsDatabase: true,
  );
  return ZarUnifiedLocalBundle(local: local, accounting: accounting);
}
