import 'dart:async';

import 'package:flutter/material.dart';

import 'zar_biometric_unlock.dart';
import 'zar_local_unlock_sheet.dart';

/// Hosts optional local unlock after a prior successful cloud auth.
///
/// Must sit **inside** [MaterialApp] (Navigator + Theme + Directionality) so
/// modal unlock sheets can open. While locked, an opaque barrier prevents
/// interaction with financial screens underneath.
///
/// - Offers opt-in once per user/workspace when device supports OS auth.
/// - On resume, if opted-in and lease expired/missing, prompts unlock.
/// - Online fallback invokes [onRequestOnlineLogin] (typically sign-out → auth gate).
/// - Fail-closed; never fake success.
class ZarLocalUnlockHost extends StatefulWidget {
  const ZarLocalUnlockHost({
    super.key,
    required this.userId,
    required this.workspaceId,
    required this.child,
    this.service,
    this.onRequestOnlineLogin,
  });

  final String userId;
  final String workspaceId;
  final Widget child;
  final ZarBiometricUnlockService? service;
  final Future<void> Function()? onRequestOnlineLogin;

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
  bool _gateReady = false;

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
  void didUpdateWidget(covariant ZarLocalUnlockHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        oldWidget.workspaceId != widget.workspaceId) {
      _offerShown = false;
      unawaited(_bootstrap());
    }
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
      final valid = await _service.hasValidLease(
        userId: widget.userId,
        workspaceId: widget.workspaceId,
      );
      if (valid) {
        if (!mounted) return;
        setState(() {
          _locked = false;
          _gateReady = true;
        });
        return;
      }
      await _promptUnlock();
      return;
    }
    if (!mounted) return;
    setState(() {
      _locked = false;
      _gateReady = true;
    });
    if (_offerShown) return;
    final supported = await _service.deviceSupportsLocalAuth();
    if (!supported || !mounted) return;
    _offerShown = true;
    await showModalBottomSheet<ZarLocalUnlockSheetResult>(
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
    final valid = await _service.hasValidLease(
      userId: widget.userId,
      workspaceId: widget.workspaceId,
    );
    if (valid) return;
    await _promptUnlock();
  }

  Future<void> _promptUnlock() async {
    if (_busy || !mounted) return;
    _busy = true;
    setState(() {
      _locked = true;
      _gateReady = true;
    });
    final result = await showModalBottomSheet<ZarLocalUnlockSheetResult>(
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
    if (result == ZarLocalUnlockSheetResult.requestOnlineLogin) {
      await _service.clearLease(
        userId: widget.userId,
        workspaceId: widget.workspaceId,
      );
      final online = widget.onRequestOnlineLogin;
      if (online != null) {
        await online();
      }
      setState(() {
        _locked = true;
        _busy = false;
      });
      return;
    }
    setState(() {
      _locked = result != ZarLocalUnlockSheetResult.unlocked;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Until the first gate decision, keep an opaque cover so financial UI
    // is not briefly visible before opt-in / lease checks finish.
    final cover = !_gateReady || _locked;
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          ignoring: cover,
          child: widget.child,
        ),
        if (cover)
          ColoredBox(
            color: const Color(0xFF12100E),
            child: Center(
              child: !_gateReady
                  ? const SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      Icons.lock_outline,
                      color: Colors.white.withValues(alpha: 0.7),
                      size: 36,
                    ),
            ),
          ),
      ],
    );
  }
}
