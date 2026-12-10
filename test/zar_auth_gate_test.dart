import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/features/auth/zar_auth_gate.dart';
import 'package:flutter_app/features/auth/zar_auth_service.dart';

class _FakeAuthService implements ZarAuthService {
  final controller = ZarAuthStateController();
  int signInCalls = 0;
  int signUpCalls = 0;
  int requestOtpCalls = 0;
  int verifyOtpCalls = 0;
  Object? nextError;

  @override
  ZarAuthUser? get currentUser => controller.current;

  @override
  Stream<ZarAuthUser?> get authStateChanges => controller.stream;

  @override
  Future<ZarAuthUser> signIn({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    final error = nextError;
    if (error != null) throw error;
    final user = ZarAuthUser(uid: 'u1', email: email);
    controller.current = user;
    return user;
  }

  @override
  Future<ZarAuthUser> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    signUpCalls++;
    final error = nextError;
    if (error != null) throw error;
    final user = ZarAuthUser(uid: 'u2', email: email);
    controller.current = user;
    return user;
  }

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> requestPhoneOtp(String phone) async {
    requestOtpCalls++;
    final error = nextError;
    if (error != null) throw error;
  }

  @override
  Future<ZarAuthUser> verifyPhoneOtp(
    String phone,
    String code, {
    String? displayName,
  }) async {
    verifyOtpCalls++;
    final error = nextError;
    if (error != null) throw error;
    final user = ZarAuthUser(uid: 'u3', email: 'p$phone@phone.zar.local');
    controller.current = user;
    return user;
  }

  @override
  Future<void> signOut() async {
    controller.current = null;
  }
}

Widget _app(_FakeAuthService? auth, {bool enablePhoneOtp = true}) =>
    MaterialApp(
      home: ZarAuthGate(
        auth: auth,
        enablePhoneOtp: enablePhoneOtp,
        child: const Scaffold(body: Text('shell-reached')),
      ),
    );

Future<void> _switchToEmailPassword(WidgetTester tester) async {
  await tester.tap(find.text('ورود با ایمیل و رمز عبور'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('local mode (no auth service) renders the shell directly', (
    tester,
  ) async {
    await tester.pumpWidget(_app(null));
    expect(find.text('shell-reached'), findsOneWidget);
    expect(find.text('ارسال کد ورود'), findsNothing);
  });

  testWidgets('cloud mode starts signed out on phone-first login', (
    tester,
  ) async {
    final auth = _FakeAuthService();
    await tester.pumpWidget(_app(auth));
    await tester.pump();
    expect(find.text('ورود با پیامک'), findsOneWidget);
    expect(find.text('ارسال کد ورود'), findsOneWidget);
    expect(find.text('shell-reached'), findsNothing);
  });

  testWidgets('phone OTP sign-in flows through the gate into the shell', (
    tester,
  ) async {
    final auth = _FakeAuthService();
    await tester.pumpWidget(_app(auth));
    await tester.pump();

    await tester.enterText(
      find.widgetWithText(TextField, 'شماره موبایل'),
      '09121234567',
    );
    await tester.tap(find.text('ارسال کد ورود'));
    await tester.pumpAndSettle();
    expect(auth.requestOtpCalls, 1);

    await tester.enterText(find.widgetWithText(TextField, 'کد پیامک'), '4242');
    await tester.tap(find.text('تأیید و ورود'));
    await tester.pumpAndSettle();

    expect(auth.verifyOtpCalls, 1);
    expect(find.text('shell-reached'), findsOneWidget);
  });

  testWidgets('email password path still signs in through the gate', (
    tester,
  ) async {
    final auth = _FakeAuthService();
    await tester.pumpWidget(_app(auth));
    await tester.pump();
    await _switchToEmailPassword(tester);

    await tester.enterText(find.widgetWithText(TextField, 'ایمیل'), 'owner@gmail.com');
    await tester.enterText(find.widgetWithText(TextField, 'رمز عبور'), 'secret1');
    await tester.tap(find.text('ورود'));
    await tester.pumpAndSettle();

    expect(auth.signInCalls, 1);
    expect(find.text('shell-reached'), findsOneWidget);
  });

  testWidgets('lab mode (phone OTP off) defaults to email password login', (
    tester,
  ) async {
    final auth = _FakeAuthService();
    await tester.pumpWidget(_app(auth, enablePhoneOtp: false));
    await tester.pump();

    expect(find.text('ورود با ایمیل و رمز'), findsOneWidget);
    expect(find.text('ارسال کد ورود'), findsNothing);
    expect(find.text('ورود با ایمیل و رمز عبور'), findsNothing);

    await tester.enterText(
      find.widgetWithText(TextField, 'ایمیل'),
      'android-lab@zarplus.lab',
    );
    await tester.enterText(find.widgetWithText(TextField, 'رمز عبور'), 'secret1');
    await tester.tap(find.text('ورود'));
    await tester.pumpAndSettle();

    expect(auth.signInCalls, 1);
    expect(auth.requestOtpCalls, 0);
    expect(find.text('shell-reached'), findsOneWidget);
  });

  testWidgets('public signup toggle is visible when launch signup is wired', (
    tester,
  ) async {
    final auth = _FakeAuthService();
    await tester.pumpWidget(_app(auth));
    await tester.pump();

    expect(find.text('ساخت حساب جدید'), findsOneWidget);
  });

  testWidgets('auth failures show the Persian message and stay on login', (
    tester,
  ) async {
    final auth = _FakeAuthService()
      ..nextError = const ZarAuthException('ایمیل یا رمز عبور صحیح نیست.');
    await tester.pumpWidget(_app(auth));
    await tester.pump();
    await _switchToEmailPassword(tester);

    await tester.enterText(find.widgetWithText(TextField, 'ایمیل'), 'owner@gmail.com');
    await tester.enterText(find.widgetWithText(TextField, 'رمز عبور'), 'wrong');
    await tester.tap(find.text('ورود'));
    await tester.pumpAndSettle();

    expect(find.text('ایمیل یا رمز عبور صحیح نیست.'), findsOneWidget);
    expect(find.text('shell-reached'), findsNothing);
  });
}
