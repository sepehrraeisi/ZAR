import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';

class ZarJournalLine {
  ZarJournalLine({
    required this.lineId,
    required this.accountId,
    required this.debitToman,
    required this.creditToman,
    this.personId,
    this.cashboxId,
    this.branchId,
    this.assetIdentityKey,
    this.quantity,
    this.originalCurrencyCode,
    this.valuationRate,
    this.valuationDate,
    this.valuationBasis,
    this.sourceDocumentId,
    this.memo,
  }) {
    if (lineId.trim().isEmpty || accountId.trim().isEmpty) {
      throw const FormatException('خط سند به شناسه حساب نیاز دارد.');
    }
    if (debitToman < BigInt.zero || creditToman < BigInt.zero) {
      throw const FormatException('مبلغ بدهکار/بستانکار منفی مجاز نیست.');
    }
    if (debitToman > BigInt.zero && creditToman > BigInt.zero) {
      throw const FormatException('یک خط نمی‌تواند همزمان بدهکار و بستانکار باشد.');
    }
    if (debitToman == BigInt.zero && creditToman == BigInt.zero) {
      throw const FormatException('خط سند با مبلغ صفر مجاز نیست.');
    }
  }

  final String lineId;
  final String accountId;
  final BigInt debitToman;
  final BigInt creditToman;
  final String? personId;
  final String? cashboxId;
  final String? branchId;
  final String? assetIdentityKey;
  final ZarAssetQuantity? quantity;
  final String? originalCurrencyCode;
  final String? valuationRate;
  final DateTime? valuationDate;
  final String? valuationBasis;
  final String? sourceDocumentId;
  final String? memo;

  Map<String, Object?> toMap() => {
    'lineId': lineId,
    'accountId': accountId,
    'debitToman': debitToman.toString(),
    'creditToman': creditToman.toString(),
    'personId': personId,
    'cashboxId': cashboxId,
    'branchId': branchId,
    'assetIdentityKey': assetIdentityKey,
    'quantity': quantity?.toMap(),
    'originalCurrencyCode': originalCurrencyCode,
    'valuationRate': valuationRate,
    'valuationDate': valuationDate?.toUtc().toIso8601String(),
    'valuationBasis': valuationBasis,
    'sourceDocumentId': sourceDocumentId,
    'memo': memo,
  };

  factory ZarJournalLine.fromMap(Map<String, Object?> map) => ZarJournalLine(
    lineId: map['lineId']! as String,
    accountId: map['accountId']! as String,
    debitToman: BigInt.parse(map['debitToman']! as String),
    creditToman: BigInt.parse(map['creditToman']! as String),
    personId: map['personId'] as String?,
    cashboxId: map['cashboxId'] as String?,
    branchId: map['branchId'] as String?,
    assetIdentityKey: map['assetIdentityKey'] as String?,
    quantity: map['quantity'] == null
        ? null
        : ZarAssetQuantity.fromMap(
            Map<String, Object?>.from(map['quantity']! as Map),
          ),
    originalCurrencyCode: map['originalCurrencyCode'] as String?,
    valuationRate: map['valuationRate'] as String?,
    valuationDate: map['valuationDate'] == null
        ? null
        : DateTime.parse(map['valuationDate']! as String).toUtc(),
    valuationBasis: map['valuationBasis'] as String?,
    sourceDocumentId: map['sourceDocumentId'] as String?,
    memo: map['memo'] as String?,
  );
}

class ZarJournalEntry {
  ZarJournalEntry({
    required this.journalId,
    required this.workspaceId,
    required this.eventId,
    required this.documentNumber,
    required this.effectiveAt,
    required this.createdAt,
    required this.periodId,
    required this.status,
    required this.policyVersion,
    required this.actorId,
    required this.lines,
    this.reversesJournalId,
    this.memo,
  }) {
    if (journalId.trim().isEmpty ||
        workspaceId.trim().isEmpty ||
        eventId.trim().isEmpty) {
      throw const FormatException('سند حسابداری ناقص است.');
    }
    if (lines.isEmpty) {
      throw const FormatException('سند بدون خط مجاز نیست.');
    }
    final debit = lines.fold(BigInt.zero, (s, l) => s + l.debitToman);
    final credit = lines.fold(BigInt.zero, (s, l) => s + l.creditToman);
    if (debit != credit) {
      throw FormatException(
        'سند نامتوازن است: بدهکار=$debit بستانکار=$credit',
      );
    }
  }

  final String journalId;
  final String workspaceId;
  final String eventId;
  final String documentNumber;
  final DateTime effectiveAt;
  final DateTime createdAt;
  final String periodId;
  final ZarJournalStatus status;
  final String policyVersion;
  final String actorId;
  final List<ZarJournalLine> lines;
  final String? reversesJournalId;
  final String? memo;

  BigInt get totalDebit =>
      lines.fold(BigInt.zero, (s, l) => s + l.debitToman);
  BigInt get totalCredit =>
      lines.fold(BigInt.zero, (s, l) => s + l.creditToman);

  Map<String, Object?> toMap() => {
    'journalId': journalId,
    'workspaceId': workspaceId,
    'eventId': eventId,
    'documentNumber': documentNumber,
    'effectiveAt': effectiveAt.toUtc().toIso8601String(),
    'createdAt': createdAt.toUtc().toIso8601String(),
    'periodId': periodId,
    'status': status.name,
    'policyVersion': policyVersion,
    'actorId': actorId,
    'lines': lines.map((l) => l.toMap()).toList(growable: false),
    'reversesJournalId': reversesJournalId,
    'memo': memo,
  };

  factory ZarJournalEntry.fromMap(Map<String, Object?> map) => ZarJournalEntry(
    journalId: map['journalId']! as String,
    workspaceId: map['workspaceId']! as String,
    eventId: map['eventId']! as String,
    documentNumber: map['documentNumber']! as String,
    effectiveAt: DateTime.parse(map['effectiveAt']! as String).toUtc(),
    createdAt: DateTime.parse(map['createdAt']! as String).toUtc(),
    periodId: map['periodId']! as String,
    status: ZarJournalStatus.values.byName(map['status']! as String),
    policyVersion: map['policyVersion']! as String,
    actorId: map['actorId']! as String,
    lines: (map['lines']! as List)
        .map((l) => ZarJournalLine.fromMap(Map<String, Object?>.from(l as Map)))
        .toList(growable: false),
    reversesJournalId: map['reversesJournalId'] as String?,
    memo: map['memo'] as String?,
  );
}
