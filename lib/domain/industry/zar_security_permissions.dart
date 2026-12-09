/// Security permissions are independent of Business Profile and Experience Mode.
/// Profile / mode changes must never mutate this snapshot.
///
/// [canViewSensitiveFinancial] gates reports, capital, profit, exports and
/// navigation into the financial hub.
/// [canViewProfessionalReports] only gates Professional display surfaces and
/// is **not** a substitute for sensitive access.
class ZarUserPermissionSnapshot {
  ZarUserPermissionSnapshot({
    required this.userId,
    required this.canPostManualJournal,
    required this.canManageMembers,
    required this.canViewSensitiveFinancial,
    required this.canViewProfessionalReports,
    this.workspaceId,
    this.role,
  });

  final String userId;
  final bool canPostManualJournal;
  final bool canManageMembers;

  /// View/export financial reports, capital, profit — membership-derived.
  final bool canViewSensitiveFinancial;

  /// Professional UI surfaces only (separate from sensitive access).
  final bool canViewProfessionalReports;

  /// Workspace this snapshot was resolved for (cross-workspace = deny).
  final String? workspaceId;

  /// Trusted membership role: `owner` / `member` / null if revoked/unknown.
  final String? role;

  ZarUserPermissionSnapshot copy() => ZarUserPermissionSnapshot(
        userId: userId,
        canPostManualJournal: canPostManualJournal,
        canManageMembers: canManageMembers,
        canViewSensitiveFinancial: canViewSensitiveFinancial,
        canViewProfessionalReports: canViewProfessionalReports,
        workspaceId: workspaceId,
        role: role,
      );

  /// Resolve from trusted workspace membership — never hardcode `true`.
  ///
  /// - Revoked / missing member / cross-workspace → all financial false.
  /// - Active `member` → sensitive reports yes; professional + manage no.
  /// - Active `owner` → full financial + professional + manage/post.
  factory ZarUserPermissionSnapshot.fromMembership({
    required String userId,
    required String workspaceId,
    required String expectedWorkspaceId,
    required String? role,
    required bool isActiveMember,
  }) {
    final sameWorkspace = workspaceId == expectedWorkspaceId;
    final active = isActiveMember && sameWorkspace && role != null;
    final isOwner = active && role == 'owner';
    final isMember = active && (role == 'owner' || role == 'member');
    return ZarUserPermissionSnapshot(
      userId: userId,
      workspaceId: workspaceId,
      role: active ? role : null,
      canPostManualJournal: isOwner,
      canManageMembers: isOwner,
      canViewSensitiveFinancial: isMember,
      // Restricted members may see sensitive summaries but not Pro surfaces.
      canViewProfessionalReports: isOwner,
    );
  }

  /// Local-first / no cloud membership: device acts as owner of [workspaceId].
  factory ZarUserPermissionSnapshot.localOwner({
    required String userId,
    required String workspaceId,
  }) =>
      ZarUserPermissionSnapshot(
        userId: userId,
        workspaceId: workspaceId,
        role: 'owner',
        canPostManualJournal: true,
        canManageMembers: true,
        canViewSensitiveFinancial: true,
        canViewProfessionalReports: true,
      );

  static ZarUserPermissionSnapshot denied(String userId) =>
      ZarUserPermissionSnapshot(
        userId: userId,
        canPostManualJournal: false,
        canManageMembers: false,
        canViewSensitiveFinancial: false,
        canViewProfessionalReports: false,
      );

  @override
  bool operator ==(Object other) =>
      other is ZarUserPermissionSnapshot &&
      other.userId == userId &&
      other.canPostManualJournal == canPostManualJournal &&
      other.canManageMembers == canManageMembers &&
      other.canViewSensitiveFinancial == canViewSensitiveFinancial &&
      other.canViewProfessionalReports == canViewProfessionalReports &&
      other.workspaceId == workspaceId &&
      other.role == role;

  @override
  int get hashCode => Object.hash(
        userId,
        canPostManualJournal,
        canManageMembers,
        canViewSensitiveFinancial,
        canViewProfessionalReports,
        workspaceId,
        role,
      );

  Map<String, Object?> toMap() => {
        'userId': userId,
        'canPostManualJournal': canPostManualJournal,
        'canManageMembers': canManageMembers,
        'canViewSensitiveFinancial': canViewSensitiveFinancial,
        'canViewProfessionalReports': canViewProfessionalReports,
        'workspaceId': workspaceId,
        'role': role,
      };
}
