import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/pocketbase/zar_workspace_membership.dart';

/// Surfaces pending workspace invites under an existing [MaterialApp].
///
/// Must be mounted as a descendant of [Navigator] / [Directionality] (typically
/// as `MaterialApp.home`). Hosting it *above* [MaterialApp] makes
/// [showDialog] and [Text] throw on every frame and freezes the UI.
class ZarPendingInvitesHost extends StatefulWidget {
  const ZarPendingInvitesHost({
    super.key,
    required this.membership,
    required this.child,
    required this.onActiveWorkspaceChanged,
  });

  final ZarWorkspaceMembershipClient membership;
  final Widget child;
  final Future<void> Function(String workspaceId) onActiveWorkspaceChanged;

  @override
  State<ZarPendingInvitesHost> createState() => _ZarPendingInvitesHostState();
}

class _ZarPendingInvitesHostState extends State<ZarPendingInvitesHost>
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
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          // Skip auto-dialog until a Navigator exists; banner still shows.
          if (Navigator.maybeOf(context) == null) return;
          _dialogShown = true;
          unawaited(_showInviteDialog(invites.first));
        });
      }
    } catch (_) {
      // Best-effort; owner path does not depend on this banner.
    }
  }

  Future<void> _showInviteDialog(ZarWorkspaceInviteRow invite) async {
    final name = invite.workspaceDisplayName ?? 'فضای کاری';
    final String? action;
    try {
      action = await showDialog<String>(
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
    } catch (_) {
      _dialogShown = false;
      return;
    }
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
