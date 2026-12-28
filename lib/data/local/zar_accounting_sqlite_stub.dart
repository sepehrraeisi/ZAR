import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_accounting_ddl.dart';
import 'zar_local_database.dart';

Never _webUnavailable() =>
    throw UnsupportedError('ZarAccountingSqlite is unavailable on web');

/// Web stub: full public surface so `flutter analyze` (multi-platform) and
/// `flutter build web` compile without FFI `sqlite3`.
class ZarAccountingSqlite {
  ZarAccountingSqlite._();

  ZarLocalDatabase? get local => null;
  final bool ownsDatabase = false;

  static const schemaVersion = ZarAccountingDdl.schemaVersion;

  /// Test-only clock surface (IO implementation). Web stub no-ops.
  static DateTime Function()? meltedAssayClockForTest;

  static void resetMeltedAssayClockForTest() {
    meltedAssayClockForTest = null;
  }

  static DateTime nextMonotonicAssayRecordedAt(
    List<ZarMeltedAssayRecord> history, {
    DateTime? nowUtc,
  }) => _webUnavailable();

  final ZarAccountingSqliteRawStub rawDatabase = ZarAccountingSqliteRawStub();

  static Future<ZarAccountingSqlite> openUnifiedMemory() async =>
      _webUnavailable();

  static Future<ZarAccountingSqlite> openDisposableC4LabFixtureMemory() async =>
      _webUnavailable();

  static Future<ZarAccountingSqlite> openUnifiedFile(String path) async =>
      _webUnavailable();

  static Future<ZarAccountingSqlite> openDisposableC4LabFixtureFile(
    String path,
  ) async => _webUnavailable();

  static ZarAccountingSqlite memory() => _webUnavailable();

  static ZarAccountingSqlite openFile(String path) => _webUnavailable();

  static ZarAccountingSqlite fromSharedDatabase(
    Object db, {
    ZarLocalDatabase? local,
    bool ownsDatabase = false,
  }) => _webUnavailable();

  bool get disposableC4LabFixture => false;

  bool hasLaterC4PoolCostEffect({
    required String workspaceId,
    required String originalEventId,
    required String sourceAssetKey,
    required String destAssetKey,
  }) => _webUnavailable();

  bool eventIsC4Held({required String workspaceId, required String eventId}) =>
      _webUnavailable();

  bool c4AffectedPoolEventMustHold({
    required String workspaceId,
    required String eventId,
  }) => _webUnavailable();

  int? eventRowId(String eventId) => _webUnavailable();

  int? eventPostingSeq(String eventId) => _webUnavailable();

  bool get hasC4LabFixtureSeal => false;

  void ensureSchema() => _webUnavailable();

  void close() {}

  Future<void> closeAsync() async {}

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
    Object? c4TrustedAtomicAuthority,
  }) => _webUnavailable();

  void bootstrapAccounts(Iterable<ZarAccount> accounts) => _webUnavailable();

  void upsertPolicy(
    ZarAccountingPolicy policy, {
    required String workspaceId,
  }) => _webUnavailable();

  void upsertPeriod(ZarAccountingOpenPeriod period) => _webUnavailable();

  BigInt accountBalanceToman({
    required String workspaceId,
    required String accountId,
    required ZarNormalBalance normal,
    DateTime? asOf,
  }) => _webUnavailable();

  String cashboxQuantity({
    required String workspaceId,
    required String cashboxId,
    required String assetIdentityKey,
  }) => _webUnavailable();

  BigInt personReceivableToman(String workspaceId, String personId) =>
      _webUnavailable();

  int journalCount(String workspaceId) => _webUnavailable();

  int eventCount(String workspaceId) => _webUnavailable();

  Map<String, Object?> exportBackup(
    String workspaceId, {
    bool includeUserPrefs = false,
  }) => _webUnavailable();

  void restoreBackup(
    Map<String, Object?> backup, {
    required String targetWorkspaceId,
    bool restoreUserPrefs = false,
  }) => _webUnavailable();

  BigInt receivableAsOf({
    required String workspaceId,
    required String personId,
    required DateTime asOf,
  }) => _webUnavailable();

  void hydrateInto(ZarAccountingLedgerStore store) => _webUnavailable();

  void validateDurableMeltedBindings(String workspaceId) => _webUnavailable();

  bool hasAccounts(String workspaceId) => false;

  void saveIndustryConfig(String workspaceId, Map<String, Object?> payload) =>
      _webUnavailable();

  Map<String, Object?>? loadIndustryConfig(String workspaceId) =>
      _webUnavailable();

  ZarManufacturedPieceRecord insertAuthorizedManufacturedCatalogRow({
    required ZarManufacturedPieceRecord record,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
    required String boundWorkspaceId,
  }) => _webUnavailable();

  ZarManufacturedPieceRecord? loadAuthorizedManufacturedCatalogRow({
    required String boundWorkspaceId,
    required String identityKey,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) => _webUnavailable();

  Map<String, ZarManufacturedPieceRecord> loadAuthorizedManufacturedCatalog({
    required String boundWorkspaceId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) => _webUnavailable();

  ZarMeltedLotRecord insertAuthorizedMeltedLot({
    required ZarMeltedLotRecord record,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
    required String boundWorkspaceId,
    bool alreadyInTransaction = false,
  }) => _webUnavailable();

  ZarMeltedLotRecord? loadAuthorizedMeltedLot({
    required String boundWorkspaceId,
    required String lotId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) => _webUnavailable();

  Map<String, ZarMeltedLotRecord> loadAuthorizedMeltedLots({
    required String boundWorkspaceId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) => _webUnavailable();

  ZarMeltedAssayRecord appendAuthorizedMeltedAssay({
    required ZarMeltedAssayRecord record,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
    required String boundWorkspaceId,
  }) => _webUnavailable();

  List<ZarMeltedAssayRecord> loadAuthorizedMeltedAssayHistory({
    required String boundWorkspaceId,
    required String lotId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) => _webUnavailable();

  ZarMeltedLotRecord? loadMeltedLotInternal({
    required String workspaceId,
    required String lotId,
  }) => _webUnavailable();

  Map<String, ZarMeltedLotRecord> loadMeltedLotsInternal(String workspaceId) =>
      _webUnavailable();

  List<ZarMeltedAssayRecord> loadMeltedAssaysInternal({
    required String workspaceId,
    required String lotId,
  }) => _webUnavailable();

  List<ZarMeltedLotBindingRecord> loadMeltedLotBindings(String workspaceId) =>
      _webUnavailable();

  void insertMeltedLotBinding(
    ZarMeltedLotBindingRecord record, {
    required bool alreadyInTransaction,
    bool validateNow = true,
  }) => _webUnavailable();

  void insertC4LotBindingPair(
    List<ZarMeltedLotBindingRecord> pair, {
    required bool alreadyInTransaction,
    Object? c4TrustedAtomicAuthority,
  }) => _webUnavailable();

  ZarC4LabAuthorizationRecord? loadC4LabAuthorization(String workspaceId) =>
      _webUnavailable();

  List<ZarC4PolicyProvenanceRecord> loadC4PolicyProvenance(
    String workspaceId,
  ) => _webUnavailable();

  void authorizeC4LabWorkspace({
    required String workspaceId,
    required String policyId,
    required String policyVersion,
  }) => _webUnavailable();

  void insertC4ChildLot(
    ZarMeltedLotRecord record, {
    required bool alreadyInTransaction,
    Object? c4TrustedAtomicAuthority,
  }) => _webUnavailable();

  void insertC4PolicyProvenance(
    ZarC4PolicyProvenanceRecord record, {
    required bool alreadyInTransaction,
    Object? c4TrustedAtomicAuthority,
  }) => _webUnavailable();

  void markC4ProvenanceReversed({
    required String workspaceId,
    required String originalEventId,
    required String reversalEventId,
    required bool alreadyInTransaction,
    Object? c4TrustedAtomicAuthority,
  }) => _webUnavailable();

  ZarManufacturedPricingSnapshot insertAuthorizedManufacturedPricingSnapshot({
    required ZarManufacturedPricingSnapshot snapshot,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
    required String boundWorkspaceId,
  }) => _webUnavailable();

  ZarManufacturedPricingSnapshot? loadAuthorizedManufacturedPricingSnapshot({
    required String boundWorkspaceId,
    required String snapshotId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) => _webUnavailable();

  String? latestAuthorizedManufacturedPricingSnapshotId({
    required String boundWorkspaceId,
    required String identityKey,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) => _webUnavailable();

  void rewriteProvisionalDeliveryObligation({
    required String eventId,
    required String serverObligationId,
    required String newFingerprint,
  }) => _webUnavailable();

  void remapPendingDeliveryAtomically({
    required String outboxId,
    required String eventId,
    required String localObligationId,
    required String serverObligationId,
    required String newFingerprint,
  }) => _webUnavailable();

  bool recoverPendingDeliveryRemapIfNeeded({
    required String outboxId,
    required String eventId,
  }) => _webUnavailable();

  String? obligationOpeningEventId(String obligationId) => _webUnavailable();

  String? obligationOpeningIdempotencyKey(String obligationId) =>
      _webUnavailable();

  String? findObligationIdByOpeningLineage({
    required String workspaceId,
    required String openingIdempotencyKey,
    required String personId,
    required String economicKind,
  }) => _webUnavailable();

  Set<String> obligationIdsFulfilledBySettlementEvent(
    String settlementEventId,
  ) => _webUnavailable();

  bool obligationIsRecognizedMonetary(String obligationId) => _webUnavailable();

  ({String linkedTradeId, String assetIdentityKey, String direction})?
  obligationCorrelationKeys(String obligationId) => _webUnavailable();

  String? eventIdForIdempotencyKey(String idempotencyKey) => _webUnavailable();

  bool isIdempotencyAcknowledged(String idempotencyKey) => _webUnavailable();

  String? findObligationIdByCorrelation({
    required String workspaceId,
    required String linkedTradeId,
    required String assetIdentityKey,
    required String direction,
    String? excludeObligationId,
    String? economicKind,
  }) => _webUnavailable();

  ({
    ZarManufacturedPieceRecord catalogPiece,
    ZarManufacturedPricingSnapshot pricingSnapshot,
  })
  resolveAuthoritativeManufacturedPurchaseBinding({
    required String boundWorkspaceId,
    required String identityKey,
    required String pricingSnapshotId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
    Map<String, Object?>? callerCatalogPiece,
    Map<String, Object?>? callerPricingSnapshot,
  }) => _webUnavailable();

  void upsertMarketRateQuote(ZarMarketRateQuote quote) => _webUnavailable();

  List<ZarMarketRateQuote> listMarketRateQuotes(String workspaceId) =>
      _webUnavailable();

  void saveUserPrefs(
    String workspaceId,
    String userId,
    Map<String, Object?> payload,
  ) => _webUnavailable();

  void rejectDirectJournalUpdate(String journalId) => _webUnavailable();

  void markEventSyncStatus(String eventId, String syncStatus) =>
      _webUnavailable();

  String? eventPayloadFingerprint(String eventId) => _webUnavailable();

  bool hasPostedEffectsForEvent(String eventId) => _webUnavailable();

  String? eventIdForIdempotency(String workspaceId, String idempotencyKey) =>
      _webUnavailable();

  Map<String, Object?>? loadReceiptByIdempotencyKey({
    required String workspaceId,
    required String idempotencyKey,
  }) => _webUnavailable();

  Map<String, Object?>? loadUserPrefs(String workspaceId, String userId) =>
      _webUnavailable();

  void applyServerAccountingSnapshot(
    Map<String, Object?> server, {
    required String workspaceId,
  }) => _webUnavailable();

  List<ZarStocktakeObservation> listStocktakeObservations(String workspaceId) =>
      _webUnavailable();

  ZarStocktakeObservation? loadStocktakeByIdempotency({
    required String workspaceId,
    required String idempotencyKey,
  }) => _webUnavailable();

  void persistStocktakeObservation(ZarStocktakeObservation row) =>
      _webUnavailable();

  void persistStocktakeObservationAndOutbox({
    required ZarStocktakeObservation row,
    required String outboxId,
    required Map<String, Object?> payload,
  }) => _webUnavailable();

  void ensureStocktakeOutbox({
    required ZarStocktakeObservation row,
    required String outboxId,
    required Map<String, Object?> payload,
  }) => _webUnavailable();

  void markStocktakeAcknowledged({
    required String workspaceId,
    required String idempotencyKey,
    DateTime? recordedAt,
    List<String>? captureBasis,
    String? authoritySeal,
  }) => _webUnavailable();

  Map<String, Object?> dumpStocktakeServerPayload(
    ZarStocktakeObservation row,
  ) => _webUnavailable();
}

/// Minimal stand-in for sqlite3 [Database] member access on web.
class ZarAccountingSqliteRawStub {
  void execute(String sql, [List<Object?> parameters = const []]) =>
      _webUnavailable();

  List<Map<String, Object?>> select(
    String sql, [
    List<Object?> parameters = const [],
  ]) => _webUnavailable();
}
