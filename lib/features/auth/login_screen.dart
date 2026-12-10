import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/zar_appearance.dart';
import '../theme/zar_brand.dart';
import 'zar_auth_identity.dart';

/// Sign-in / sign-up experience for cloud mode, styled with the ZAR+ tokens
/// (gold seed #C08A3D, Vazirmatn, input fill #F6F4F1 r14) so it reads as the
/// front door of the same app that mounts after sign-in.
///
/// Default (when OTP callbacks are wired): **phone → SMS code** for both
/// login and signup. Email + password is an explicit secondary path.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.onSignIn,
    required this.onResetPassword,
    this.onSignUp,
    this.onRequestPhoneOtp,
    this.onVerifyPhoneOtp,
  });

  final Future<void> Function(String email, String password) onSignIn;
  final Future<void> Function(String email) onResetPassword;

  /// When provided (cloud mode) a sign-up toggle appears so the workspace
  /// owner can create their account with phone OTP or email+password.
  final Future<void> Function(
    String email,
    String password, {
    String? displayName,
  })?
  onSignUp;

  final Future<void> Function(String phone)? onRequestPhoneOtp;
  final Future<void> Function(
    String phone,
    String code, {
    String? displayName,
  })?
  onVerifyPhoneOtp;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _identity = TextEditingController();
  final _password = TextEditingController();
  final _displayName = TextEditingController();
  final _otp = TextEditingController();
  final _identityFocus = FocusNode();
  bool _obscure = true;
  bool _busy = false;
  bool _signUpMode = false;
  bool _otpSent = false;
  /// Secondary path: email + password. Default is phone OTP when available.
  bool _emailPasswordMode = false;
  String? _error;

  bool get _otpEnabled =>
      widget.onRequestPhoneOtp != null && widget.onVerifyPhoneOtp != null;

  bool get _usePhoneOtp => _otpEnabled && !_emailPasswordMode;

  @override
  void dispose() {
    _identity.dispose();
    _password.dispose();
    _displayName.dispose();
    _otp.dispose();
    _identityFocus.dispose();
    super.dispose();
  }

  void _switchToEmailPassword() {
    setState(() {
      _emailPasswordMode = true;
      _otpSent = false;
      _otp.clear();
      _error = null;
    });
    _identityFocus.requestFocus();
  }

  void _switchToPhoneOtp() {
    setState(() {
      _emailPasswordMode = false;
      _otpSent = false;
      _otp.clear();
      _password.clear();
      _error = null;
    });
    _identityFocus.requestFocus();
  }

  Future<void> _submit() async {
    final identity = _identity.text.trim();
    if (_usePhoneOtp) {
      if (identity.isEmpty) {
        setState(() => _error = 'شماره موبایل را وارد کنید.');
        return;
      }
      if (!zarLooksLikePhoneIdentity(identity)) {
        setState(() => _error = 'یک شماره موبایل کامل وارد کنید (مثلاً ۰۹۱۲xxxxxxx).');
        return;
      }
      await _submitPhoneOtp(identity);
      return;
    }

    if (identity.isEmpty) {
      setState(() => _error = 'ایمیل را وارد کنید.');
      return;
    }
    if (!zarLooksLikeEmail(identity)) {
      setState(() => _error = 'یک ایمیل معتبر وارد کنید.');
      return;
    }

    final password = _password.text;
    if (password.isEmpty) {
      setState(() => _error = 'ایمیل و رمز عبور را وارد کنید.');
      return;
    }
    if (_signUpMode && password.length < 8) {
      setState(() => _error = 'رمز عبور باید حداقل ۸ نویسه باشد.');
      return;
    }
    await _run(
      _signUpMode
          ? () => widget.onSignUp!(
              identity,
              password,
              displayName: _displayName.text.trim().isEmpty
                  ? null
                  : _displayName.text.trim(),
            )
          : () => widget.onSignIn(identity, password),
    );
  }

  Future<void> _submitPhoneOtp(String phone) async {
    if (!_otpSent) {
      final ok = await _run(() => widget.onRequestPhoneOtp!(phone));
      if (ok && mounted) {
        setState(() {
          _otpSent = true;
          _error = null;
        });
      }
      return;
    }
    final code = _otp.text.trim();
    if (code.length < 4) {
      setState(() => _error = 'کد پیامک‌شده را وارد کنید.');
      return;
    }
    await _run(
      () => widget.onVerifyPhoneOtp!(
        phone,
        code,
        displayName: _displayName.text.trim().isEmpty
            ? null
            : _displayName.text.trim(),
      ),
    );
  }

  Future<void> _resetPassword() async {
    final identity = _identity.text.trim();
    if (_usePhoneOtp) {
      setState(() {
        _otpSent = false;
        _otp.clear();
        _error = null;
      });
      final ok = await _run(() => widget.onRequestPhoneOtp!(identity));
      if (ok && mounted) {
        setState(() => _otpSent = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('کد جدید ارسال شد.')),
        );
      }
      return;
    }
    if (identity.isEmpty || !zarLooksLikeEmail(identity)) {
      setState(() => _error = 'برای بازیابی رمز، ایمیل حساب را وارد کنید.');
      return;
    }
    final sent = await _run(() => widget.onResetPassword(identity));
    if (sent && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لینک بازیابی رمز عبور ارسال شد.')),
      );
    }
  }

  Future<bool> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      return true;
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final phoneOtp = _usePhoneOtp;
    final glass = context.zarGlass;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                theme.colorScheme.primary.withValues(alpha: 0.18),
                theme.scaffoldBackgroundColor,
                theme.colorScheme.surface,
              ],
              stops: const [0.0, 0.42, 1.0],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 12),
                        Text(
                          zarProductBrandName,
                          key: const ValueKey('login-brand'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _signUpMode
                              ? 'افتتاح فضای کاری جدید'
                              : 'میز کار طلا و ارز',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _signUpMode
                              ? (phoneOtp
                                  ? 'ثبت‌نام با پیامک'
                                  : 'ساخت حساب با ایمیل')
                              : (phoneOtp
                                  ? 'ورود با پیامک'
                                  : 'ورود با ایمیل و رمز'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 28),
                        Center(
                          child: Container(
                            width: 88,
                            height: 88,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(color: glass.stroke, width: 1.2),
                              boxShadow: [
                                BoxShadow(
                                  color: theme.colorScheme.primary
                                      .withValues(alpha: 0.18),
                                  blurRadius: 24,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.asset(
                              zarProductBrandMarkAsset,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),
                        ZarGlassPanel(
                          borderRadius: 22,
                          padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_signUpMode) ...[
                                TextField(
                                  controller: _displayName,
                                  enabled: !_busy,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'نام نمایشی (اختیاری)',
                                    prefixIcon: Icon(CupertinoIcons.person),
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              TextField(
                                controller: _identity,
                                focusNode: _identityFocus,
                                enabled: !_busy,
                                keyboardType: phoneOtp
                                    ? TextInputType.phone
                                    : TextInputType.emailAddress,
                                textDirection: TextDirection.ltr,
                                autofillHints: phoneOtp
                                    ? const [AutofillHints.telephoneNumber]
                                    : const [
                                        AutofillHints.username,
                                        AutofillHints.email,
                                      ],
                                onChanged: (_) {
                                  if (phoneOtp && _otpSent) {
                                    setState(() {
                                      _otpSent = false;
                                      _otp.clear();
                                    });
                                  } else {
                                    setState(() {});
                                  }
                                },
                                onSubmitted: (_) => _submit(),
                                decoration: InputDecoration(
                                  labelText:
                                      phoneOtp ? 'شماره موبایل' : 'ایمیل',
                                  helperText: phoneOtp
                                      ? 'مثلاً ۰۹۱۲xxxxxxx'
                                      : 'مثلاً name@example.com',
                                  prefixIcon: Icon(
                                    phoneOtp
                                        ? CupertinoIcons.phone
                                        : CupertinoIcons.mail,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (phoneOtp && _otpSent) ...[
                                TextField(
                                  controller: _otp,
                                  enabled: !_busy,
                                  keyboardType: TextInputType.number,
                                  textDirection: TextDirection.ltr,
                                  autofillHints: const [
                                    AutofillHints.oneTimeCode
                                  ],
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(8),
                                  ],
                                  onSubmitted: (_) => _submit(),
                                  decoration: const InputDecoration(
                                    labelText: 'کد پیامک',
                                    helperText: 'کد ۴ رقمی پیامک‌شده',
                                    prefixIcon:
                                        Icon(CupertinoIcons.lock_shield),
                                  ),
                                ),
                              ] else if (!phoneOtp) ...[
                                TextField(
                                  controller: _password,
                                  enabled: !_busy,
                                  obscureText: _obscure,
                                  textDirection: TextDirection.ltr,
                                  autofillHints: const [
                                    AutofillHints.password
                                  ],
                                  onSubmitted: (_) => _submit(),
                                  decoration: InputDecoration(
                                    labelText: 'رمز عبور',
                                    prefixIcon:
                                        const Icon(CupertinoIcons.lock),
                                    suffixIcon: IconButton(
                                      tooltip: _obscure
                                          ? 'نمایش رمز'
                                          : 'پنهان کردن رمز',
                                      onPressed: _busy
                                          ? null
                                          : () => setState(
                                                () => _obscure = !_obscure,
                                              ),
                                      icon: Icon(
                                        _obscure
                                            ? CupertinoIcons.eye
                                            : CupertinoIcons.eye_slash,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                              if (_error != null) ...[
                                const SizedBox(height: 14),
                                Semantics(
                                  liveRegion: true,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.errorContainer,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.error_outline,
                                          size: 18,
                                          color: theme
                                              .colorScheme.onErrorContainer,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _error!,
                                            style: theme.textTheme.bodySmall!
                                                .copyWith(
                                              color: theme.colorScheme
                                                  .onErrorContainer,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 20),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(52),
                                ),
                                onPressed: _busy ? null : _submit,
                                child: _busy
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Text(
                                        phoneOtp
                                            ? (_otpSent
                                                ? 'تأیید و ورود'
                                                : (_signUpMode
                                                    ? 'ارسال کد ثبت‌نام'
                                                    : 'ارسال کد ورود'))
                                            : (_signUpMode
                                                ? 'ساخت حساب'
                                                : 'ورود'),
                                      ),
                              ),
                            ],
                          ),
                        ),
                        if (widget.onSignUp != null && !_signUpMode) ...[
                          const SizedBox(height: 12),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                            ),
                            onPressed: _busy
                                ? null
                                : () {
                                    _identityFocus.requestFocus();
                                    setState(() {
                                      _signUpMode = true;
                                      _otpSent = false;
                                      _otp.clear();
                                      _error = null;
                                    });
                                  },
                            child: const Text('ساخت حساب جدید'),
                          ),
                        ],
                        if (widget.onSignUp != null && _signUpMode)
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () {
                                    _identityFocus.requestFocus();
                                    setState(() {
                                      _signUpMode = false;
                                      _otpSent = false;
                                      _otp.clear();
                                      _error = null;
                                    });
                                  },
                            child: const Text(
                              'قبلاً حساب ساخته‌اید؟ وارد شوید',
                            ),
                          ),
                        if (_otpEnabled) ...[
                          const SizedBox(height: 4),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : (phoneOtp
                                    ? _switchToEmailPassword
                                    : _switchToPhoneOtp),
                            child: Text(
                              phoneOtp
                                  ? 'ورود با ایمیل و رمز عبور'
                                  : 'ورود با شماره موبایل و پیامک',
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        if ((!_signUpMode && !phoneOtp) ||
                            (phoneOtp && _otpSent))
                          TextButton(
                            onPressed: _busy ? null : _resetPassword,
                            child: Text(
                              phoneOtp ? 'ارسال مجدد کد' : 'فراموشی رمز عبور',
                            ),
                          ),
                        if (_signUpMode)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              phoneOtp
                                  ? 'شماره موبایل را بزنید؛ کد پیامک می‌آید و وارد می‌شوید. '
                                      'ثبت‌نام و ورود با همان مسیر انجام می‌شود.'
                                  : 'با ساخت حساب، یک فضای کاری اختصاصی برای شما ساخته می‌شود.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
