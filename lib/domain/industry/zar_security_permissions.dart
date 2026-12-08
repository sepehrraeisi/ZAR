/// Security permissions are independent of Business Profile and Experience Mode.
/// Profile / mode changes must never mutate this snapshot.
class ZarUserPermissionSnapshot {
  ZarUserPermissionSnapshot({
    required this.userId,
    required this.canPostManualJournal,
    required this.canManageMembers,
    required this.canViewProfessionalReports,
  });

  final String userId;
  final bool canPostManualJournal;
  final bool canManageMembers;
  final bool canViewProfessionalReports;

  ZarUserPermissionSnapshot copy() => ZarUserPermissionSnapshot(
    userId: userId,
    canPostManualJournal: canPostManualJournal,
    canManageMembers: canManageMembers,
    canViewProfessionalReports: canViewProfessionalReports,
  );

  @override
  bool operator ==(Object other) =>
      other is ZarUserPermissionSnapshot &&
      other.userId == userId &&
      other.canPostManualJournal == canPostManualJournal &&
      other.canManageMembers == canManageMembers &&
      other.canViewProfessionalReports == canViewProfessionalReports;

  @override
  int get hashCode => Object.hash(
    userId,
    canPostManualJournal,
    canManageMembers,
    canViewProfessionalReports,
  );

  Map<String, Object?> toMap() => {
    'userId': userId,
    'canPostManualJournal': canPostManualJournal,
    'canManageMembers': canManageMembers,
    'canViewProfessionalReports': canViewProfessionalReports,
  };
}
