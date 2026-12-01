import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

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
    ZarTokenStore? tokenStore,
  }) : _tokenStore = tokenStore;

  final ZarAuthService auth;
  final ZarPocketBaseClient client;
  final ZarLocalDatabase localDatabase;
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

  Future<void> _remountActiveWorkspace(String workspaceId) async {
    await _pinStore.write(workspaceId);
    if (!mounted) return;
    setState(() => _mountRetry += 1);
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
            return _PendingInvitesHost(
              membership: membership,
              onActiveWorkspaceChanged: _remountActiveWorkspace,
              child: RepositoryZarPlusAppV2(
                businessId: mount.workspaceId,
                key: ValueKey(
                  'cloud-shell-${mount.workspaceId}-offline-${mount.startedOffline}',
                ),
                repository: mount.repository,
                syncStatus: mount.syncStatus,
                workspaceMembership: membership,
                onSwitchWorkspace: _remountActiveWorkspace,
                account: ZarAccountSection(
                  email: accountEmail,
                  serverUrl: widget.client.baseUrl,
                  userId: user.uid,
                  onSignOut: widget.auth.signOut,
                  loadProfile: membership.getProfile,
                  saveProfile: ({required displayName, required phone}) =>
                      membership.updateProfile(
                        displayName: displayName,
                        phone: phone,
                      ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<_CloudMount> _resolveMount(ZarAuthUser user) async {
    final resolved = await _bootstrapper.resolveFor(user, widget.client);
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
        body: const {'displayName': 'ZAR+'},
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

class _PendingInvitesHost extends StatefulWidget {
  const _PendingInvitesHost({
    required this.membership,
    required this.child,
    required this.onActiveWorkspaceChanged,
  });

  final ZarWorkspaceMembershipClient membership;
  final Widget child;
  final Future<void> Function(String workspaceId) onActiveWorkspaceChanged;

  @override
  State<_PendingInvitesHost> createState() => _PendingInvitesHostState();
}

class _PendingInvitesHostState extends State<_PendingInvitesHost>
    with WidgetsBindingObserver {
  List<ZarWorkspaceInviteRow> _invites = const [];
  bool _busy = false;
  bool _dialogShown = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh(showDialogIfNeeded: true));
    _poll = Timer.periodic(const Duration(seconds: 45), (_) {
      unawaited(_refresh(showDialogIfNeeded: false));
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refresh(showDialogIfNeeded: true));
    }
  }

  Future<void> _refresh({required bool showDialogIfNeeded}) async {
    try {
      final invites = await widget.membership.listMyInvites();
      if (!mounted) return;
      setState(() => _invites = invites);
      if (showDialogIfNeeded && invites.isNotEmpty && !_dialogShown) {
        _dialogShown = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_showInviteDialog(invites.first));
        });
      }
    } catch (_) {
      // Best-effort; owner path does not depend on this banner.
    }
  }

  Future<void> _showInviteDialog(ZarWorkspaceInviteRow invite) async {
    final name = invite.workspaceDisplayName ?? 'فضای کاری';
    final action = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text('دعوت به «$name»'),
        content: const Text(
          'یک دعوت عضویت دارید. با پذیرش، این فضای کاری فعال می‌شود؛ '
          'فضای شخصی‌تان حذف نمی‌شود و از تنظیمات قابل بازگشت است.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'later'),
            child: const Text('بعداً'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'decline'),
            child: const Text('رد'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'accept'),
            child: const Text('پذیرش'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (action == 'accept') {
      await _accept(invite);
    } else if (action == 'decline') {
      await _decline(invite);
    }
  }

  Future<void> _accept(ZarWorkspaceInviteRow invite) async {
    setState(() => _busy = true);
    try {
      final accepted = await widget.membership.acceptInvite(
        inviteId: invite.id,
        expectedEpoch: invite.workspaceEpoch,
      );
      if (!mounted) return;
      final name = invite.workspaceDisplayName ?? 'فضای کاری';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'دعوت «$name» پذیرفته شد. فضای شخصی‌تان در تنظیمات قابل بازگشت است.',
          ),
        ),
      );
      await widget.onActiveWorkspaceChanged(accepted.activeWorkspaceId);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('پذیرش دعوت ناموفق بود: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decline(ZarWorkspaceInviteRow invite) async {
    setState(() => _busy = true);
    try {
      await widget.membership.declineInvite(inviteId: invite.id);
      await _refresh(showDialogIfNeeded: false);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('رد دعوت ناموفق بود: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_invites.isEmpty) return widget.child;
    final invite = _invites.first;
    final name = invite.workspaceDisplayName ?? 'فضای کاری';
    return Stack(
      children: [
        widget.child,
        Positioned(
          left: 12,
          right: 12,
          bottom: 88,
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(14),
            color: const Color(0xFFFFF8EF),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'دعوت به «$name»',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'در انتظار پذیرفتن — می‌توانید بپذیرید یا رد کنید.',
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _busy ? null : () => _decline(invite),
                          child: const Text('رد'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          onPressed: _busy ? null : () => _accept(invite),
                          child: const Text('پذیرش'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
