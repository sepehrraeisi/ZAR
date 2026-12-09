import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../data/local/zar_accounting_sqlite.dart';
import '../../data/local/zar_local_database.dart';
import '../../data/local/zar_local_repository.dart';
import '../../data/local/zar_sync_outbox.dart';
import '../../data/pocketbase/zar_cloud_offline_repository.dart';
import '../../data/pocketbase/zar_pocketbase_client.dart';
import '../../data/pocketbase/zar_pocketbase_repository.dart';
import '../../data/pocketbase/zar_workspace_membership.dart';
import '../../repository_phase_a2_app_v2.dart';
import '../backup/backup_screen.dart';
import 'zar_auth_identity.dart';
import 'zar_auth_service.dart';
import 'zar_biometric_unlock.dart';
import 'zar_local_unlock_host.dart';
import 'zar_token_store.dart';
import 'zar_workspace_pin_store.dart';

/// Cloud-mode shell: after sign-in it resolves (or bootstraps) the user's
/// workspace and mounts the repository-backed app against the PocketBase
/// server. Remounts when the workspace changes; the auth gate above it
/// decides between this and the login screen.
///
/// Offline cold-start (ADR): if the network fails but a workspace pin and
/// local Drift cache exist, the shell still mounts with a sync banner.
class ZarCloudShell extends StatefulWidget {
  const ZarCloudShell({
    super.key,
    required this.auth,
    required this.client,
    required this.localDatabase,
    this.accountingDb,
    ZarTokenStore? tokenStore,
  }) : _tokenStore = tokenStore;

  final ZarAuthService auth;
  final ZarPocketBaseClient client;
  final ZarLocalDatabase localDatabase;
  final ZarAccountingSqlite? accountingDb;
  final ZarTokenStore? _tokenStore;

  @override
  State<ZarCloudShell> createState() => _ZarCloudShellState();
}

class _ZarCloudShellState extends State<ZarCloudShell> {
  late final ZarWorkspacePinStore _pinStore = ZarWorkspacePinStore(
    tokenStore: widget._tokenStore,
  );
  late final ZarPocketBaseWorkspaceBootstrapper _bootstrapper =
      ZarPocketBaseWorkspaceBootstrapper(pinStore: _pinStore);

  /// Bumped by cold-fail retry, invite accept, or workspace switch.
  int _mountRetry = 0;

  /// Set by switch/accept so the next mount trusts the server-confirmed id
  /// instead of racing a possibly-stale `users.workspace` read.
  String? _preferredWorkspaceId;

  Future<void> _remountActiveWorkspace(String workspaceId) async {
    final next = workspaceId.trim();
    if (next.isEmpty) return;
    await _pinStore.write(next);
    // Shared Drift outbox is not workspace-tagged — drop it on pin change so
    // drain cannot push the previous shop's writes into the new one.
    await ZarSyncOutbox(widget.localDatabase).clearAll();
    if (!mounted) return;
    setState(() {
      _preferredWorkspaceId = next;
      _mountRetry += 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<ZarAuthUser?>(
      stream: widget.auth.authStateChanges,
      builder: (context, snapshot) {
        final user = widget.auth.currentUser ?? snapshot.data;
        if (user == null) {
          return const SizedBox.shrink();
        }
        return FutureBuilder<_CloudMount>(
          key: ValueKey('cloud-user-${user.uid}-retry-$_mountRetry'),
          future: _resolveMount(user),
          builder: (context, workspaceSnapshot) {
            if (workspaceSnapshot.hasError) {
              final detail = workspaceSnapshot.error.toString();
              return Directionality(
                textDirection: TextDirection.rtl,
                child: Material(
                  color: const Color(0xFFFBFAF8),
                  child: Scaffold(
                    backgroundColor: const Color(0xFFFBFAF8),
                    body: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'اتصال به سرور برقرار نشد و نسخهٔ محلی آماده‌ای هم نیست. '
                              'یک‌بار با اینترنت وارد شوید تا داده روی این دستگاه ذخیره شود.',
                              textAlign: TextAlign.center,
                            ),
                            if (detail.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                detail,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF6B5E4E),
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFC08A3D),
                                foregroundColor: const Color(0xFF1F1300),
                              ),
                              onPressed: () {
                                setState(() => _mountRetry += 1);
                              },
                              child: const Text('تلاش دوباره'),
                            ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: () async {
                                await widget.auth.signOut();
                              },
                              child: const Text('خروج از حساب و ورود دوباره'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }
            if (!workspaceSnapshot.hasData) {
              return const Directionality(
                textDirection: TextDirection.rtl,
                child: Material(
                  child: Scaffold(
                    body: Center(child: CupertinoActivityIndicator()),
                  ),
                ),
              );
            }
            final mount = workspaceSnapshot.data!;
            final membership = ZarWorkspaceMembershipClient(
              client: widget.client,
              workspaceId: mount.workspaceId,
            );
            final accountEmail = zarIsSyntheticPhoneEmail(user.email)
                ? ''
                : (user.email ?? '');
            // Invite host must sit *inside* MaterialApp (see
            // RepositoryZarPlusAppV2.home). Wrapping outside leaves
            // showDialog/Text without Navigator/Directionality and freezes
            // cold start on devices with a pending invite (moto e13).
            return ZarLocalUnlockHost(
              userId: user.uid,
              workspaceId: mount.workspaceId,
              child: RepositoryZarPlusAppV2(
                businessId: mount.workspaceId,
                key: ValueKey(
                  'cloud-shell-${mount.workspaceId}-offline-${mount.startedOffline}',
                ),
                repository: mount.repository,
                accountingDb: widget.accountingDb,
                syncStatus: mount.syncStatus,
                workspaceMembership: membership,
                onSwitchWorkspace: _remountActiveWorkspace,
                account: ZarAccountSection(
                  email: accountEmail,
                  serverUrl: widget.client.baseUrl,
                  userId: user.uid,
                  onSignOut: () async {
                    final unlock = ZarBiometricUnlockService();
                    await unlock.invalidate(
                      userId: user.uid,
                      workspaceId: mount.workspaceId,
                    );
                    await widget.auth.signOut();
                  },
                  loadProfile: membership.getProfile,
                  saveProfile: ({required displayName, required phone}) =>
                      membership.updateProfile(
                        displayName: displayName,
                        phone: phone,
                      ),
                  confirmPassword: (password) async {
                    final identity = (user.email ?? '').trim().isNotEmpty
                        ? user.email!.trim()
                        : accountEmail;
                    if (identity.isEmpty) {
                      throw const FormatException(
                        'شناسه حساب برای تأیید نیست.',
                      );
                    }
                    await widget.client.authWithPassword(
                      'users',
                      identity: identity,
                      password: password,
                    );
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<_CloudMount> _resolveMount(ZarAuthUser user) async {
    final preferred = _preferredWorkspaceId?.trim();
    _preferredWorkspaceId = null;
    final ZarWorkspaceResolveResult resolved;
    if (preferred != null && preferred.isNotEmpty) {
      await _pinStore.write(preferred);
      resolved = ZarWorkspaceResolveResult(
        workspaceId: preferred,
        fromPin: false,
      );
    } else {
      resolved = await _bootstrapper.resolveFor(user, widget.client);
    }
    final remote = ZarPocketBaseRepository(
      client: widget.client,
      workspaceId: resolved.workspaceId,
      businessId: resolved.workspaceId,
    );
    final local = ZarLocalRepository(widget.localDatabase);
    await local.ensureReady();
    final outbox = ZarSyncOutbox(widget.localDatabase);
    final syncStatus = ValueNotifier(
      resolved.fromPin
          ? ZarCloudSyncStatus.offline
          : ZarCloudSyncStatus.online,
    );
    final repository = ZarCloudOfflineRepository(
      remote: remote,
      local: local,
      outbox: outbox,
      accounting: widget.accountingDb,
      syncStatus: syncStatus,
    );
    if (resolved.fromPin) {
      await repository.prepareOfflineSession();
    }
    return _CloudMount(
      workspaceId: resolved.workspaceId,
      repository: repository,
      syncStatus: syncStatus,
      startedOffline: resolved.fromPin,
    );
  }
}

class _CloudMount {
  const _CloudMount({
    required this.workspaceId,
    required this.repository,
    required this.syncStatus,
    required this.startedOffline,
  });

  final String workspaceId;
  final ZarCloudOfflineRepository repository;
  final ValueNotifier<ZarCloudSyncStatus> syncStatus;
  final bool startedOffline;
}

class ZarWorkspaceResolveResult {
  const ZarWorkspaceResolveResult({
    required this.workspaceId,
    required this.fromPin,
  });

  final String workspaceId;
  final bool fromPin;
}

/// Ensures a signed-in user owns (or belongs to) exactly one workspace and
/// pins it locally so offline cold-start can skip the network bootstrap.
class ZarPocketBaseWorkspaceBootstrapper {
  ZarPocketBaseWorkspaceBootstrapper({ZarWorkspacePinStore? pinStore})
    : _pinStore = pinStore ?? ZarWorkspacePinStore();

  final ZarWorkspacePinStore _pinStore;

  Future<ZarWorkspaceResolveResult> resolveFor(
    ZarAuthUser user,
    ZarPocketBaseClient client,
  ) async {
    try {
      final record = await client.getRecord('users', id: user.uid);
      final existing = record['workspace'];
      if (existing is String && existing.isNotEmpty) {
        await _pinStore.write(existing);
        return ZarWorkspaceResolveResult(
          workspaceId: existing,
          fromPin: false,
        );
      }
      // Revoke unpins users.workspace — drop any stale offline pin before
      // bootstrapping a fresh personal workspace.
      await _pinStore.clear();
      final response = await client.requestJson(
        'POST',
        '/api/zar/bootstrap/workspace',
        body: const {'displayName': 'فروشگاه من'},
      );
      final workspaceId = response['workspaceId'];
      if (workspaceId is! String || workspaceId.isEmpty) {
        throw const FormatException('Bootstrap response missing workspaceId.');
      }
      await _pinStore.write(workspaceId);
      return ZarWorkspaceResolveResult(
        workspaceId: workspaceId,
        fromPin: false,
      );
    } on ZarPocketBaseTransportException {
      final pinned = await _pinStore.read();
      if (pinned != null) {
        return ZarWorkspaceResolveResult(workspaceId: pinned, fromPin: true);
      }
      rethrow;
    } on ZarPocketBaseException catch (error) {
      if (error.statusCode == 0 ||
          (error.statusCode >= 500 && error.statusCode < 600)) {
        final pinned = await _pinStore.read();
        if (pinned != null) {
          return ZarWorkspaceResolveResult(workspaceId: pinned, fromPin: true);
        }
      }
      rethrow;
    }
  }
}
