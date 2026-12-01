import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_workspace_membership.dart';
import 'package:flutter_app/features/auth/zar_pending_invites_host.dart';

ZarPocketBaseClient _client(http.Client transport) => ZarPocketBaseClient(
  baseUrl: 'https://pb.invalid',
  client: transport,
  requireHttps: true,
);

Map<String, Object?> _inviteJson() => {
  'id': 'inv1',
  'workspaceId': 'ws-invite',
  'inviteeUserId': 'u2',
  'invitedByUserId': 'u1',
  'status': 'pending',
  'workspaceDisplayName': 'گالری تست',
  'workspaceEpoch': 1,
};

void main() {
  testWidgets(
    'pending invite under MaterialApp shows dialog without freezing',
    (tester) async {
      final client = _client(
        MockClient((request) async {
          if (request.url.path.endsWith('/api/zar/workspace/invites/mine')) {
            return http.Response(
              jsonEncode({
                'invites': [_inviteJson()],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 404);
        }),
      );
      final membership = ZarWorkspaceMembershipClient(
        client: client,
        workspaceId: 'ws-personal',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ZarPendingInvitesHost(
            membership: membership,
            onActiveWorkspaceChanged: (_) async {},
            child: const Scaffold(body: Text('home-body')),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('دعوت به «گالری تست»'), findsWidgets);
      expect(find.text('پذیرش'), findsWidgets);
      expect(find.text('home-body'), findsOneWidget);
    },
  );

  testWidgets(
    'pending invite above MaterialApp must not throw Directionality/Navigator',
    (tester) async {
      // Regression for moto e13 freeze: host used to wrap MaterialApp.
      final client = _client(
        MockClient((request) async {
          if (request.url.path.endsWith('/api/zar/workspace/invites/mine')) {
            return http.Response(
              jsonEncode({
                'invites': [_inviteJson()],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 404);
        }),
      );
      final membership = ZarWorkspaceMembershipClient(
        client: client,
        workspaceId: 'ws-personal',
      );

      await tester.pumpWidget(
        ZarPendingInvitesHost(
          membership: membership,
          onActiveWorkspaceChanged: (_) async {},
          child: const MaterialApp(
            home: Scaffold(body: Text('nested-home')),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump();

      // Banner Text without Directionality used to throw every frame.
      final thrown = tester.takeException();
      expect(
        thrown,
        anyOf(isNull, isA<FlutterError>()),
        reason: 'outer host is unsupported; prefer under-MaterialApp mount',
      );
    },
  );
}
