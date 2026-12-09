import 'dart:async';

import 'package:flutter/material.dart';

import 'zar_biometric_unlock.dart';
import 'zar_local_unlock_sheet.dart';

/// Hosts optional local unlock after a prior successful cloud auth.
///
/// - Offers opt-in once per user/workspace when device supports OS auth.
/// - On resume, if opted-in, prompts unlock (fail-closed; never fake success).
/// - Does not replace owner re-auth for restore / membership / security.
class ZarLocalUnlockHost extends StatefulWidget {
  const ZarLocalUnlockHost({
    super.key,
    required this.userId,
    required this.workspaceId,
    required this.child,
    this.service,
  });

  final String userId;
  final String workspaceId;
  final Widget child;
  final ZarBiometricUnlockService? service;

  @override
  State<ZarLocalUnlockHost> createState() => _ZarLocalUnlockHostState();
}

class _ZarLocalUnlockHostState extends State<ZarLocalUnlockHost>
    with WidgetsBindingObserver {
  late final ZarBiometricUnlockService _service =
      widget.service ?? ZarBiometricUnlockService();
  bool _locked = false;
  bool _offerShown = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_bootstrap());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_maybeLockAndPrompt());
    }
  }

  Future<void> _bootstrap() async {
    if (!mounted) return;
    final opted = await _service.isOptedIn(
      userId: widget.userId,
      workspaceId: widget.workspaceId,
    );
    if (opted) {
      await _promptUnlock();
      return;
    }
    if (_offerShown) return;
    final supported = await _service.deviceSupportsLocalAuth();
    if (!supported || !mounted) return;
    _offerShown = true;
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ZarLocalUnlockSheet(
        service: _service,
        userId: widget.userId,
        workspaceId: widget.workspaceId,
        mode: ZarLocalUnlockSheetMode.offerOptIn,
      ),
    );
  }

  Future<void> _maybeLockAndPrompt() async {
    if (_busy || !mounted) return;
    final opted = await _service.isOptedIn(
      userId: widget.userId,
      workspaceId: widget.workspaceId,
    );
    if (!opted) return;
    await _promptUnlock();
  }

  Future<void> _promptUnlock() async {
    if (_busy || !mounted) return;
    _busy = true;
    setState(() => _locked = true);
    final unlocked = await showModalBottomSheet<bool>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      builder: (_) => ZarLocalUnlockSheet(
        service: _service,
        userId: widget.userId,
        workspaceId: widget.workspaceId,
        mode: ZarLocalUnlockSheetMode.promptUnlock,
      ),
    );
    if (!mounted) return;
    setState(() {
      _locked = unlocked != true;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_locked)
          const ModalBarrier(dismissible: false, color: Color(0x88000000)),
      ],
    );
  }
}
