import 'package:flutter/material.dart';

import 'zar_biometric_unlock.dart';

enum ZarLocalUnlockSheetMode { offerOptIn, promptUnlock }

/// Result of the unlock sheet — online login must navigate to a real auth flow.
enum ZarLocalUnlockSheetResult {
  unlocked,
  dismissed,
  requestOnlineLogin,
}

/// Opt-in / unlock UI for local device authentication after first cloud login.
class ZarLocalUnlockSheet extends StatefulWidget {
  const ZarLocalUnlockSheet({
    super.key,
    required this.service,
    required this.userId,
    required this.workspaceId,
    this.mode = ZarLocalUnlockSheetMode.promptUnlock,
  });

  final ZarBiometricUnlockService service;
  final String userId;
  final String workspaceId;
  final ZarLocalUnlockSheetMode mode;

  @override
  State<ZarLocalUnlockSheet> createState() => _ZarLocalUnlockSheetState();
}

class _ZarLocalUnlockSheetState extends State<ZarLocalUnlockSheet> {
  String? _message;
  bool _busy = false;

  Future<void> _enable() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final supported = await widget.service.deviceSupportsLocalAuth();
    if (!supported) {
      setState(() {
        _busy = false;
        _message =
            'این دستگاه ورود سریع سخت‌افزاری را پشتیبانی نمی‌کند. از ورود آنلاین استفاده کنید.';
      });
      return;
    }
    final outcome = await widget.service.authenticate(
      localizedReason: 'فعال‌سازی ورود سریع تایتان گلد',
    );
    if (outcome != ZarLocalUnlockOutcome.success) {
      setState(() {
        _busy = false;
        _message = _label(outcome);
      });
      return;
    }
    await widget.service.setOptIn(
      userId: widget.userId,
      workspaceId: widget.workspaceId,
      enabled: true,
    );
    await widget.service.markLease(
      userId: widget.userId,
      workspaceId: widget.workspaceId,
    );
    if (!mounted) return;
    Navigator.pop(context, ZarLocalUnlockSheetResult.unlocked);
  }

  Future<void> _unlock() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final outcome = await widget.service.authenticate(
      localizedReason: 'باز کردن تایتان گلد',
    );
    if (outcome == ZarLocalUnlockOutcome.success) {
      await widget.service.markLease(
        userId: widget.userId,
        workspaceId: widget.workspaceId,
      );
      if (!mounted) return;
      Navigator.pop(context, ZarLocalUnlockSheetResult.unlocked);
      return;
    }
    setState(() {
      _busy = false;
      _message = _label(outcome);
    });
  }

  String _label(ZarLocalUnlockOutcome outcome) => switch (outcome) {
        ZarLocalUnlockOutcome.success => 'موفق',
        ZarLocalUnlockOutcome.canceled => 'لغو شد',
        ZarLocalUnlockOutcome.failed => 'احراز هویت ناموفق بود',
        ZarLocalUnlockOutcome.unavailable =>
          'ورود سریع روی این دستگاه در دسترس نیست',
        ZarLocalUnlockOutcome.notEnrolled =>
          'بیومتریک یا PIN دستگاه ثبت نشده است',
        ZarLocalUnlockOutcome.lockedOut => 'دستگاه موقتاً قفل شده است',
      };

  @override
  Widget build(BuildContext context) {
    final offer = widget.mode == ZarLocalUnlockSheetMode.offerOptIn;
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              offer ? 'فعال‌سازی ورود سریع' : 'باز کردن برنامه',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              offer
                  ? 'پس از ورود موفق، می‌توانید با اثر انگشت، چهره یا Windows Hello برنامه را بدون پیامک دوباره باز کنید. اجباری نیست.'
                  : 'برای ادامه، هویت دستگاه را تأیید کنید. عملیات حساس همچنان تأیید جداگانه می‌خواهد.',
              style: theme.textTheme.bodyMedium,
            ),
            if (_message != null) ...[
              const SizedBox(height: 12),
              Text(
                _message!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : (offer ? _enable : _unlock),
              child: Text(offer ? 'فعال کردن' : 'ادامه'),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => Navigator.pop(
                        context,
                        offer
                            ? ZarLocalUnlockSheetResult.dismissed
                            : ZarLocalUnlockSheetResult.requestOnlineLogin,
                      ),
              child: Text(offer ? 'الان نه' : 'ورود آنلاین'),
            ),
          ],
        ),
      ),
    );
  }
}
