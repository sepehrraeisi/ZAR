/// Named operational tills within a workspace (multi-cashbox slice 1).
const zarDefaultCashboxId = 'cashbox-main';
const zarDefaultCashboxName = 'صندوق اصلی';

class ZarCashbox {
  ZarCashbox({
    required this.id,
    required String name,
    this.archived = false,
    required this.createdAt,
    required this.updatedAt,
    this.createdBy,
  }) : name = name.trim() {
    if (id.trim().isEmpty || this.name.isEmpty) {
      throw const FormatException('Cashbox id and name are required.');
    }
  }

  final String id;
  final String name;
  final bool archived;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? createdBy;

  ZarCashbox copyWith({
    String? name,
    bool? archived,
    DateTime? updatedAt,
    String? createdBy,
    bool clearCreatedBy = false,
  }) => ZarCashbox(
    id: id,
    name: name ?? this.name,
    archived: archived ?? this.archived,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    createdBy: clearCreatedBy ? null : createdBy ?? this.createdBy,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'archived': archived,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    if (createdBy != null) 'createdBy': createdBy,
  };

  factory ZarCashbox.fromMap(Map<String, Object?> map) => ZarCashbox(
    id: map['id']! as String,
    name: map['name']! as String,
    archived: map['archived'] as bool? ?? false,
    createdAt: DateTime.parse(map['createdAt']! as String).toUtc(),
    updatedAt: DateTime.parse(map['updatedAt']! as String).toUtc(),
    createdBy: map['createdBy'] as String?,
  );
}

String zarResolveCashboxName(
  String? cashboxId,
  Iterable<ZarCashbox> cashboxes,
) {
  final id = cashboxId?.trim();
  if (id == null || id.isEmpty) return zarDefaultCashboxName;
  for (final cashbox in cashboxes) {
    if (cashbox.id == id) return cashbox.name;
  }
  return zarDefaultCashboxName;
}

String zarCashboxAttributionLabel(String cashboxName) => 'از صندوق $cashboxName';

String? zarCashboxAttributionForId(
  String? cashboxId,
  Iterable<ZarCashbox> cashboxes,
) {
  final id = cashboxId?.trim();
  if (id == null || id.isEmpty) return null;
  return zarCashboxAttributionLabel(zarResolveCashboxName(id, cashboxes));
}

List<ZarCashbox> zarInitialCashboxes({DateTime? now, String? createdBy}) {
  final stamp = now ?? DateTime.utc(2026, 1, 1);
  return [
    ZarCashbox(
      id: zarDefaultCashboxId,
      name: zarDefaultCashboxName,
      createdAt: stamp,
      updatedAt: stamp,
      createdBy: createdBy ?? 'system',
    ),
  ];
}