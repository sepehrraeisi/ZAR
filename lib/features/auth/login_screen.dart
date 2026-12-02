import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'zar_auth_identity.dart';

/// Sign-in / sign-up experience for cloud mode, styled with the ZAR+ tokens
/// (gold seed #C08A3D, Vazirmatn, input fill #F6F4F1 r14) so it reads as the
/// front door of the same app that mounts after sign-in.
///
/// Email path: email + password (+ reset mail).
/// Phone path (when [onRequestPhoneOtp] / [onVerifyPhoneOtp] provided): OTP SMS.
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
  /// owner can create their account with email-or-phone + password/OTP.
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
  String? _error;

  bool get _otpEnabled =>
      widget.onRequestPhoneOtp != null && widget.onVerifyPhoneOtp != null;

  bool get _identityIsPhone => zarLooksLikePhoneIdentity(_identity.text.trim());

  bool get _usePhoneOtp => _otpEnabled && _identityIsPhone;

  @override
  void dispose() {
    _identity.dispose();
    _password.dispose();
    _displayName.dispose();
    _otp.dispose();
    _identityFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final identity = _identity.text.trim();
    if (identity.isEmpty) {
      setState(() => _error = 'ایمیل یا موبایل را وارد کنید.');
      return;
    }
    if (!zarLooksLikeEmail(identity) && !zarLooksLikePhoneIdentity(identity)) {
      setState(
        () => _error = 'یک ایمیل معتبر یا شماره موبایل کامل وارد کنید.',
      );
      return;
    }

    if (_usePhoneOtp) {
      await _submitPhoneOtp(identity);
      return;
    }

    final password = _password.text;
    if (password.isEmpty) {
      setState(() => _error = 'ایمیل یا موبایل و رمز عبور را وارد کنید.');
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
      // «فراموشی رمز» for phone = resend OTP.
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

  /// Runs the auth action, returning whether it succeeded. Auth failures carry
  /// ready-to-show Persian messages (`ZarAuthException.toString`).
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
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 24),
                      Center(
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          alignment: Alignment.center,
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              'Z+',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.onPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          'ZAR+',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _signUpMode
                            ? 'ساخت فضای کاری مشترک'
                            : 'ورود به فضای کاری',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 34),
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
                        keyboardType: TextInputType.emailAddress,
                        textDirection: TextDirection.ltr,
                        autofillHints: const [
                          AutofillHints.username,
                          AutofillHints.email,
                          AutofillHints.telephoneNumber,
                        ],
                        onChanged: (_) => setState(() {
                          if (!_identityIsPhone) {
                            _otpSent = false;
                            _otp.clear();
                          }
                        }),
                        onSubmitted: (_) => _submit(),
                        decoration: const InputDecoration(
                          labelText: 'ایمیل یا موبایل',
                          helperText: 'مثلاً نام@دامنه یا ۰۹۱۲xxxxxxx',
                          prefixIcon: Icon(CupertinoIcons.person_crop_circle),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (phoneOtp && _otpSent) ...[
                        TextField(
                          controller: _otp,
                          enabled: !_busy,
                          keyboardType: TextInputType.number,
                          textDirection: TextDirection.ltr,
                          autofillHints: const [AutofillHints.oneTimeCode],
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(8),
                          ],
                          onSubmitted: (_) => _submit(),
                          decoration: const InputDecoration(
                            labelText: 'کد پیامک',
                            helperText: 'کد ۴ رقمی پیامک‌شده',
                            prefixIcon: Icon(CupertinoIcons.lock_shield),
                          ),
                        ),
                      ] else if (!phoneOtp) ...[
                        TextField(
                          controller: _password,
                          enabled: !_busy,
                          obscureText: _obscure,
                          textDirection: TextDirection.ltr,
                          autofillHints: const [AutofillHints.password],
                          onSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            labelText: 'رمز عبور',
                            prefixIcon: const Icon(CupertinoIcons.lock),
                            suffixIcon: IconButton(
                              tooltip: _obscure ? 'نمایش رمز' : 'پنهان کردن رمز',
                              onPressed: _busy
                                  ? null
                                  : () => setState(() => _obscure = !_obscure),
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
                                  color: theme.colorScheme.onErrorContainer,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _error!,
                                    style: theme.textTheme.bodySmall!.copyWith(
                                      color: theme.colorScheme.onErrorContainer,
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
                                    : (_signUpMode ? 'ساخت حساب' : 'ورود'),
                              ),
                      ),
                      if (widget.onSignUp != null && !_signUpMode) ...[
                        const SizedBox(height: 10),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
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
                          child: const Text('قبلاً حساب ساخته‌اید؟ وارد شوید'),
                        ),
                      const SizedBox(height: 8),
                      if ((!_signUpMode && !phoneOtp) ||
                          (phoneOtp && _otpSent))
                        TextButton(
                          onPressed: _busy ? null : _resetPassword,
                          child: Text(
                            phoneOtp
                                ? 'ارسال مجدد کد'
                                : 'فراموشی رمز عبور',
                          ),
                        ),
                      if (_signUpMode)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            phoneOtp
                                ? 'با شماره موبایل، کد پیامک می‌گیرید و وارد می‌شوید. '
                                    'اگر تلفن نمی‌دهید، با ایمیل و رمز ثبت‌نام کنید.'
                                : 'با ساخت حساب، یک فضای کاری اختصاصی برای شما ساخته می‌شود. '
                                    'می‌توانید با ایمیل یا شماره موبایل ثبت‌نام کنید.',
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
    );
  }
}
