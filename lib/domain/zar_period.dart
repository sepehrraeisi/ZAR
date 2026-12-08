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

  factory ZarPeriod.fromMap(Map<String, Object?> map) {
    final id = map['id'];
    final label = map['label'];
    final startsRaw = map['startsAt'] ?? map['starts_at'];
    final endsRaw = map['endsAt'] ?? map['ends_at'];
    final lockedAtRaw = map['lockedAt'] ?? map['locked_at'];
    if (id is! String ||
        label is! String ||
        startsRaw is! String ||
        endsRaw is! String) {
      throw const FormatException(
        'Period id, label, startsAt, and endsAt are required.',
      );
    }
    final startsAt = DateTime.parse(startsRaw).toUtc();
    final endsAt = DateTime.parse(endsRaw).toUtc();
    // Open / unlocked period rows (lab + pre-lock seeds) may omit lockedAt.
    final lockedAt = lockedAtRaw is String && lockedAtRaw.trim().isNotEmpty
        ? DateTime.parse(lockedAtRaw).toUtc()
        : startsAt;
    return ZarPeriod(
      id: id,
      label: label,
      startsAt: startsAt,
      endsAt: endsAt,
      lockedAt: lockedAt,
      lockedBy: map['lockedBy'] as String? ?? map['locked_by'] as String?,
    );
  }
}
