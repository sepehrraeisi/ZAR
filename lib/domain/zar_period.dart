/// Locked accounting window for a workspace (period-lock slice 1).
class ZarPeriod {
  ZarPeriod({
    required this.id,
    required String label,
    required this.startsAt,
    required this.endsAt,
    required this.lockedAt,
    this.lockedBy,
  }) : label = label.trim() {
    if (id.trim().isEmpty || this.label.isEmpty) {
      throw const FormatException('Period id and label are required.');
    }
    if (endsAt.isBefore(startsAt)) {
      throw const FormatException('Period endsAt must be on/after startsAt.');
    }
  }

  final String id;
  final String label;
  final DateTime startsAt;
  final DateTime endsAt;
  final DateTime lockedAt;
  final String? lockedBy;

  bool covers(DateTime instant) {
    final ms = instant.toUtc().millisecondsSinceEpoch;
    return ms >= startsAt.toUtc().millisecondsSinceEpoch &&
        ms <= endsAt.toUtc().millisecondsSinceEpoch;
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'label': label,
    'startsAt': startsAt.toUtc().toIso8601String(),
    'endsAt': endsAt.toUtc().toIso8601String(),
    'lockedAt': lockedAt.toUtc().toIso8601String(),
    if (lockedBy != null) 'lockedBy': lockedBy,
  };

  factory ZarPeriod.fromMap(Map<String, Object?> map) => ZarPeriod(
    id: map['id']! as String,
    label: map['label']! as String,
    startsAt: DateTime.parse(map['startsAt']! as String).toUtc(),
    endsAt: DateTime.parse(map['endsAt']! as String).toUtc(),
    lockedAt: DateTime.parse(map['lockedAt']! as String).toUtc(),
    lockedBy: map['lockedBy'] as String?,
  );
}
