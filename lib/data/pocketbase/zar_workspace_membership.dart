import 'dart:math';

import 'zar_pocketbase_client.dart';

/// Thrown when the signed-in user is no longer a workspace member (403).
class ZarMembershipRevokedException implements Exception {
  const ZarMembershipRevokedException([
    this.message = 'عضویت شما در این فضای کاری لغو شده است.',
  ]);

  final String message;

  @override
  String toString() => message;
}

bool zarIsMembershipDenied(Object error) {
  if (error is! ZarPocketBaseException) return false;
  if (error.statusCode != 403) return false;
  final message = error.message.toLowerCase();
  return message.contains('not a workspace member') ||
      message.contains('workspace member');
}

Never zarThrowIfMembershipDenied(ZarPocketBaseException error) {
  if (zarIsMembershipDenied(error)) {
    throw const ZarMembershipRevokedException();
  }
  throw error;
}

/// Snapshot of one workspace member row from `/api/zar/workspace/members/list`.
class ZarWorkspaceMemberRow {
  const ZarWorkspaceMemberRow({
    required this.userId,
    required this.email,
    required this.role,
    this.displayName,
  });

  final String userId;
  final String? email;
  final String? displayName;
  final String role;

  bool get isOwner => role == 'owner';

  factory ZarWorkspaceMemberRow.fromJson(Map<String, Object?> json) {
    return ZarWorkspaceMemberRow(
      userId: json['userId']! as String,
      email: json['email'] as String?,
      displayName: json['displayName'] as String?,
      role: json['role']! as String,
    );
  }
}

class ZarUserLookupMatch {
  const ZarUserLookupMatch({
    required this.userId,
    this.email,
    this.displayName,
    this.phone,
  });

  final String userId;
  /// Masked email from lookup (never full PII in typeahead).
  final String? email;
  final String? displayName;
  /// Masked phone from lookup.
  final String? phone;

  String get primaryLabel {
    final name = (displayName ?? '').trim();
    if (name.isNotEmpty) return name;
    if ((email ?? '').trim().isNotEmpty) return email!.trim();
    if ((phone ?? '').trim().isNotEmpty) return phone!.trim();
    return userId;
  }

  factory ZarUserLookupMatch.fromJson(Map<String, Object?> json) {
    return ZarUserLookupMatch(
      userId: json['userId']! as String,
      email: json['email'] as String?,
      displayName: json['displayName'] as String?,
      phone: json['phone'] as String?,
    );
  }
}

class ZarWorkspaceSummary {
  const ZarWorkspaceSummary({
    required this.id,
    required this.displayName,
    required this.role,
    required this.isActive,
  });

  final String id;
  final String displayName;
  final String role;
  final bool isActive;

  factory ZarWorkspaceSummary.fromJson(Map<String, Object?> json) {
    return ZarWorkspaceSummary(
      id: json['id']! as String,
      displayName: (json['displayName'] as String?)?.trim().isNotEmpty == true
          ? json['displayName']! as String
          : 'فضای کاری',
      role: json['role']! as String,
      isActive: json['isActive'] == true,
    );
  }
}

class ZarWorkspaceInviteRow {
  const ZarWorkspaceInviteRow({
    required this.id,
    required this.workspaceId,
    required this.inviteeUserId,
    required this.invitedByUserId,
    required this.status,
    this.created,
    this.respondedAt,
    this.inviteeEmail,
    this.inviteeDisplayName,
    this.workspaceDisplayName,
    this.workspaceEpoch = 0,
  });

  final String id;
  final String workspaceId;
  final String inviteeUserId;
  final String invitedByUserId;
  final String status;
  final Object? created;
  final Object? respondedAt;
  final String? inviteeEmail;
  final String? inviteeDisplayName;
  final String? workspaceDisplayName;
  final int workspaceEpoch;

  factory ZarWorkspaceInviteRow.fromJson(Map<String, Object?> json) {
    return ZarWorkspaceInviteRow(
      id: json['id']! as String,
      workspaceId: json['workspaceId']! as String,
      inviteeUserId: json['inviteeUserId']! as String,
      invitedByUserId: json['invitedByUserId']! as String,
      status: json['status']! as String,
      created: json['created'],
      respondedAt: json['respondedAt'],
      inviteeEmail: json['inviteeEmail'] as String?,
      inviteeDisplayName: json['inviteeDisplayName'] as String?,
      workspaceDisplayName: json['workspaceDisplayName'] as String?,
      workspaceEpoch: (json['workspaceEpoch'] as num?)?.toInt() ?? 0,
    );
  }
}

class ZarUserProfile {
  const ZarUserProfile({
    required this.userId,
    required this.email,
    this.displayName,
    this.phone,
  });

  final String userId;
  final String email;
  final String? displayName;
  final String? phone;

  factory ZarUserProfile.fromJson(Map<String, Object?> json) {
    return ZarUserProfile(
      userId: json['userId']! as String,
      email: (json['email'] as String?) ?? '',
      displayName: json['displayName'] as String?,
      phone: json['phone'] as String?,
    );
  }
}

/// Owner-only membership admin + invite v2 against dedicated PocketBase routes.
class ZarWorkspaceMembershipClient {
  ZarWorkspaceMembershipClient({
    required ZarPocketBaseClient client,
    required this.workspaceId,
  }) : _client = client;

  final ZarPocketBaseClient _client;
  final String workspaceId;

  final _random = Random.secure();

  String _idempotencyKey() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<({
    bool actorIsOwner,
    int epoch,
    List<ZarWorkspaceMemberRow> members,
  })> listMembers() async {
    final result = await _client.requestJson(
      'GET',
      '/api/zar/workspace/members/list?workspaceId=$workspaceId',
    );
    final raw = result['members']! as List;
    return (
      actorIsOwner: result['actorIsOwner'] == true,
      epoch: (result['epoch'] as num).toInt(),
      members: raw
          .map(
            (row) => ZarWorkspaceMemberRow.fromJson(
              Map<String, Object?>.from(row! as Map),
            ),
          )
          .toList(),
    );
  }

  Future<int> addMemberByEmail({
    required String email,
    required int expectedEpoch,
  }) async {
    final result = await _client.requestJson(
      'POST',
      '/api/zar/workspace/members/add',
      body: {
        'workspaceId': workspaceId,
        'email': email.trim(),
        'expectedEpoch': expectedEpoch,
        'idempotencyKey': _idempotencyKey(),
      },
    );
    final record = Map<String, Object?>.from(result['record']! as Map);
    return (record['epoch'] as num).toInt();
  }

  Future<int> removeMember({
    required String userId,
    required int expectedEpoch,
  }) async {
    final result = await _client.requestJson(
      'POST',
      '/api/zar/workspace/members/remove',
      body: {
        'workspaceId': workspaceId,
        'userId': userId,
        'expectedEpoch': expectedEpoch,
        'idempotencyKey': _idempotencyKey(),
      },
    );
    final record = Map<String, Object?>.from(result['record']! as Map);
    return (record['epoch'] as num).toInt();
  }

  Future<List<ZarUserLookupMatch>> lookupUsers(String query) async {
    final q = Uri.encodeQueryComponent(query.trim());
    final result = await _client.requestJson(
      'GET',
      '/api/zar/users/lookup?workspaceId=$workspaceId&q=$q',
    );
    final raw = result['matches']! as List;
    return [
      for (final row in raw)
        ZarUserLookupMatch.fromJson(Map<String, Object?>.from(row! as Map)),
    ];
  }

  Future<List<ZarWorkspaceInviteRow>> listPendingInvites() async {
    final result = await _client.requestJson(
      'GET',
      '/api/zar/workspace/invites/list?workspaceId=$workspaceId',
    );
    final raw = result['invites']! as List;
    return [
      for (final row in raw)
        ZarWorkspaceInviteRow.fromJson(Map<String, Object?>.from(row! as Map)),
    ];
  }

  Future<List<ZarWorkspaceInviteRow>> listMyInvites() async {
    final result = await _client.requestJson(
      'GET',
      '/api/zar/workspace/invites/mine',
    );
    final raw = result['invites']! as List;
    return [
      for (final row in raw)
        ZarWorkspaceInviteRow.fromJson(Map<String, Object?>.from(row! as Map)),
    ];
  }

  Future<ZarWorkspaceInviteRow> createInvite({
    required String inviteeUserId,
  }) async {
    final result = await _client.requestJson(
      'POST',
      '/api/zar/workspace/invites/create',
      body: {
        'workspaceId': workspaceId,
        'inviteeUserId': inviteeUserId,
        'idempotencyKey': _idempotencyKey(),
      },
    );
    return ZarWorkspaceInviteRow.fromJson(
      Map<String, Object?>.from(result['invite']! as Map),
    );
  }

  Future<void> cancelInvite({required String inviteId}) async {
    await _client.requestJson(
      'POST',
      '/api/zar/workspace/invites/cancel',
      body: {'inviteId': inviteId},
    );
  }

  Future<({int revision, String activeWorkspaceId})> acceptInvite({
    required String inviteId,
    required int expectedEpoch,
  }) async {
    final result = await _client.requestJson(
      'POST',
      '/api/zar/workspace/invites/accept',
      body: {
        'inviteId': inviteId,
        'expectedEpoch': expectedEpoch,
        'idempotencyKey': _idempotencyKey(),
      },
    );
    final active =
        (result['activeWorkspaceId'] as String?) ??
        (result['record'] is Map
            ? (Map<String, Object?>.from(result['record']! as Map)['id']
                  as String?)
            : null);
    if (active == null || active.isEmpty) {
      throw const ZarPocketBaseProtocolException('missing activeWorkspaceId');
    }
    final revision = result['revision'] is num
        ? (result['revision'] as num).toInt()
        : (Map<String, Object?>.from(result['record']! as Map)['epoch'] as num)
              .toInt();
    return (revision: revision, activeWorkspaceId: active);
  }

  Future<void> declineInvite({required String inviteId}) async {
    await _client.requestJson(
      'POST',
      '/api/zar/workspace/invites/decline',
      body: {'inviteId': inviteId},
    );
  }

  Future<ZarUserProfile> getProfile() async {
    final result = await _client.requestJson('GET', '/api/zar/users/profile');
    return ZarUserProfile.fromJson(
      Map<String, Object?>.from(result['profile']! as Map),
    );
  }

  Future<ZarUserProfile> updateProfile({
    required String displayName,
    required String phone,
  }) async {
    final result = await _client.requestJson(
      'POST',
      '/api/zar/users/profile',
      body: {
        'displayName': displayName.trim(),
        'phone': phone.trim(),
      },
    );
    return ZarUserProfile.fromJson(
      Map<String, Object?>.from(result['profile']! as Map),
    );
  }

  Future<ZarWorkspaceSummary> renameWorkspace({
    required String workspaceId,
    required String displayName,
  }) async {
    final result = await _client.requestJson(
      'POST',
      '/api/zar/workspace/rename',
      body: {
        'workspaceId': workspaceId,
        'displayName': displayName.trim(),
      },
    );
    final id = result['workspaceId'];
    final name = result['displayName'];
    if (id is! String || name is! String) {
      throw const ZarPocketBaseProtocolException('invalid rename response');
    }
    return ZarWorkspaceSummary(
      id: id,
      displayName: name,
      role: 'owner',
      isActive: true,
    );
  }

  Future<List<ZarWorkspaceSummary>> listMyWorkspaces() async {
    final result = await _client.requestJson(
      'GET',
      '/api/zar/workspace/mine',
    );
    final raw = result['workspaces']! as List;
    return [
      for (final row in raw)
        ZarWorkspaceSummary.fromJson(Map<String, Object?>.from(row! as Map)),
    ];
  }

  Future<String> switchWorkspace(String nextWorkspaceId) async {
    final result = await _client.requestJson(
      'POST',
      '/api/zar/workspace/switch',
      body: {'workspaceId': nextWorkspaceId},
    );
    final id = result['activeWorkspaceId'];
    if (id is! String || id.isEmpty) {
      throw const ZarPocketBaseProtocolException('missing activeWorkspaceId');
    }
    return id;
  }

  /// Owner-only: lock an accounting window (online). No shopkeeper unlock.
  Future<void> lockPeriod({
    required String workspaceId,
    required String label,
    required DateTime startsAt,
    required DateTime endsAt,
    String? id,
  }) async {
    await _client.requestJson(
      'POST',
      '/api/zar/period/lock',
      body: {
        'workspaceId': workspaceId,
        'label': label,
        'startsAt': startsAt.toUtc().toIso8601String(),
        'endsAt': endsAt.toUtc().toIso8601String(),
        if (id != null && id.isNotEmpty) 'id': id,
      },
    );
  }
}
