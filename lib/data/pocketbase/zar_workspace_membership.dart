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
  });

  final String userId;
  final String? email;
  final String role;

  bool get isOwner => role == 'owner';

  factory ZarWorkspaceMemberRow.fromJson(Map<String, Object?> json) {
    return ZarWorkspaceMemberRow(
      userId: json['userId']! as String,
      email: json['email'] as String?,
      role: json['role']! as String,
    );
  }
}

/// Owner-only membership admin against dedicated PocketBase routes.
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
}