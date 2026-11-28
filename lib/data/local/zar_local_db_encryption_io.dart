import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart';

import 'zar_local_db_key_store.dart';

/// Escape a SQLite string literal (single-quote doubling).
String zarEscapeSqlString(String source) => source.replaceAll("'", "''");

bool zarHasCipher(Object database) {
  if (database is! CommonDatabase) {
    return false;
  }
  try {
    return database.select('PRAGMA cipher;').isNotEmpty;
  } catch (_) {
    return false;
  }
}

/// One-time plaintext → encrypted migration (Drift docs / SQLite3MultipleCiphers).
///
/// Copies [plaintextPath] via `VACUUM INTO`, applies `PRAGMA rekey`, then
/// replaces [encryptedPath] and deletes the plaintext file.
Future<void> zarMigratePlaintextToEncrypted({
  required String plaintextPath,
  required String encryptedPath,
  required String passphrase,
}) async {
  final existing = File(plaintextPath);
  final encrypted = File(encryptedPath);
  if (!await existing.exists() || await encrypted.exists()) {
    return;
  }

  final tmp = File('${encrypted.path}.tmp');
  if (await tmp.exists()) {
    await tmp.delete();
  }

  final escapedTmp = zarEscapeSqlString(tmp.path);
  final escapedKey = zarEscapeSqlString(passphrase);

  final plaintextDb = sqlite3.open(plaintextPath)
    ..execute("VACUUM INTO '$escapedTmp'");
  plaintextDb.close();

  final encryptedDb = sqlite3.open(tmp.path);
  if (!zarHasCipher(encryptedDb)) {
    encryptedDb.close();
    if (await tmp.exists()) {
      await tmp.delete();
    }
    throw StateError(
      'SQLite3MultipleCiphers is not available; cannot encrypt local DB.',
    );
  }
  encryptedDb.execute("PRAGMA rekey = '$escapedKey'");
  encryptedDb.close();

  await tmp.rename(encryptedPath);
  await existing.delete();
}

/// Opens the production local DB executor.
///
/// On Android release/device builds: encrypted file `zar_plus_local_enc.sqlite`
/// with Keystore-derived passphrase, migrating `zar_plus_local.sqlite` once.
/// Elsewhere (tests / desktop): plaintext `zar_plus_local` via [driftDatabase].
Future<QueryExecutor> openZarLocalQueryExecutor({
  ZarLocalDbKeyStore? keyStore,
  bool forcePlaintext = false,
}) async {
  final useEncryption =
      !forcePlaintext &&
      !kIsWeb &&
      !kDebugMode && // keep debug plaintext for hot-reload ergonomics
      Platform.isAndroid;

  if (!useEncryption) {
    return driftDatabase(name: 'zar_plus_local');
  }

  final passphrase = await (keyStore ?? ZarLocalDbKeyStore()).ensurePassphrase();
  final docs = await getApplicationDocumentsDirectory();
  final sep = Platform.pathSeparator;
  final plaintextPath = '${docs.path}${sep}zar_plus_local.sqlite';
  final encryptedPath = '${docs.path}${sep}zar_plus_local_enc.sqlite';

  await zarMigratePlaintextToEncrypted(
    plaintextPath: plaintextPath,
    encryptedPath: encryptedPath,
    passphrase: passphrase,
  );

  final escapedKey = zarEscapeSqlString(passphrase);
  return driftDatabase(
    name: 'zar_plus_local_enc',
    native: DriftNativeOptions(
      databasePath: () async => encryptedPath,
      setup: (db) {
        if (!zarHasCipher(db)) {
          throw StateError(
            'SQLite3MultipleCiphers is not available; cannot open encrypted DB.',
          );
        }
        db.execute("PRAGMA key = '$escapedKey'");
      },
    ),
  );
}

/// Device-QA helper: when `--dart-define=ZAR_ENCRYPT_DIAG=true`, write a
/// non-secret status file under the app external files dir (adb-readable on
/// many devices) proving the on-disk header is not plaintext SQLite.
///
/// Call after the first Drift touch so the encrypted file exists.
Future<void> zarMaybeWriteEncryptionDiagForDevice({
  bool forcePlaintext = false,
}) async {
  const enabled = bool.fromEnvironment('ZAR_ENCRYPT_DIAG');
  if (!enabled || !Platform.isAndroid) {
    return;
  }
  try {
    final docs = await getApplicationDocumentsDirectory();
    final sep = Platform.pathSeparator;
    final plaintextPath = '${docs.path}${sep}zar_plus_local.sqlite';
    final encryptedPath = '${docs.path}${sep}zar_plus_local_enc.sqlite';
    final useEncryption = !forcePlaintext && !kDebugMode;
    final mode = useEncryption ? 'encrypted' : 'plaintext';
    final dbPath = useEncryption ? encryptedPath : plaintextPath;

    final ext = await getExternalStorageDirectory();
    if (ext == null) {
      return;
    }
    final db = File(dbPath);
    final plain = File(plaintextPath);
    final exists = await db.exists();
    var headerHex = '';
    var looksPlainSqlite = false;
    if (exists) {
      final raf = await db.open();
      try {
        final bytes = await raf.read(16);
        headerHex = bytes
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join();
        looksPlainSqlite =
            bytes.length >= 15 &&
            String.fromCharCodes(bytes.take(15)) == 'SQLite format 3';
      } finally {
        await raf.close();
      }
    }
    final out = File(
      '${ext.path}${sep}zar_local_db_enc_diag.txt',
    );
    await out.writeAsString(
      [
        'mode=$mode',
        'dbExists=$exists',
        'dbPath=$dbPath',
        'plaintextRemains=${await plain.exists()}',
        'headerHex=$headerHex',
        'looksPlainSqlite=$looksPlainSqlite',
        'utc=${DateTime.now().toUtc().toIso8601String()}',
      ].join('\n'),
      flush: true,
    );
  } catch (_) {
    // Diagnostics must never block DB open.
  }
}
