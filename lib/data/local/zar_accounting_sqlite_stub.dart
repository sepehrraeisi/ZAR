import '../../domain/accounting/zar_accounting.dart';
import 'zar_accounting_ddl.dart';
import 'zar_local_database.dart';

/// Web stub: keeps types in the compile graph without FFI `sqlite3`.
///
/// Production product surface is Android; web is CI preview / smoke only.
class ZarAccountingSqlite {
  ZarAccountingSqlite._();

  final ZarLocalDatabase? local = null;
  final bool ownsDatabase = false;

  static const schemaVersion = ZarAccountingDdl.schemaVersion;

  static Future<ZarAccountingSqlite> openUnifiedMemory() async {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }

  static Future<ZarAccountingSqlite> openUnifiedFile(String path) async {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }

  static ZarAccountingSqlite memory() {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }

  static ZarAccountingSqlite openFile(String path) {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }

  static ZarAccountingSqlite fromSharedDatabase(
    Object db, {
    ZarLocalDatabase? local,
    bool ownsDatabase = false,
  }) {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }

  /// Fake handle so `db.rawDatabase.execute/select` still type-checks on web.
  final ZarAccountingSqliteRawStub rawDatabase = ZarAccountingSqliteRawStub();

  void ensureSchema() {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }

  void close() {}

  Future<void> closeAsync() async {}

  bool hasAccounts(String workspaceId) => false;

  void hydrateInto(ZarAccountingLedgerStore store) {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }

  void bootstrapAccounts(Iterable<ZarAccount> accounts) {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }

  void upsertPolicy(
    ZarAccountingPolicy policy, {
    required String workspaceId,
  }) {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }

  void upsertPeriod(ZarAccountingOpenPeriod period) {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }

  void commitReceipt({
    required ZarPostingReceipt receipt,
    required Map<String, Object?> commandPayload,
    required String engineVersion,
    bool debugFailAfterJournal = false,
    Iterable<ZarAccount> ensureAccounts = const [],
    ZarAccountingPolicy? policy,
    ZarAccountingOpenPeriod? period,
    String syncStatus = 'provisional',
    bool alreadyInTransaction = false,
  }) {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }

  Map<String, Object?> exportBackup(
    String workspaceId, {
    bool includeUserPrefs = true,
  }) {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }

  void restoreBackup(
    Map<String, Object?> backup, {
    required String targetWorkspaceId,
    bool restoreUserPrefs = false,
  }) {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }

  void markEventSyncStatus(String eventId, String syncStatus) {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }

  String? eventPayloadFingerprint(String eventId) {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }

  bool hasPostedEffectsForEvent(String eventId) {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }

  void applyServerAccountingSnapshot(
    Map<String, Object?> server, {
    required String workspaceId,
  }) {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }
}

/// Minimal stand-in for sqlite3 [Database] member access on web.
class ZarAccountingSqliteRawStub {
  void execute(String sql, [List<Object?> parameters = const []]) {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }

  List<Map<String, Object?>> select(
    String sql, [
    List<Object?> parameters = const [],
  ]) {
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');
  }
}
