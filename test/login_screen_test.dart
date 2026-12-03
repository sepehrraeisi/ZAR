import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/features/auth/login_screen.dart';

void main() {
  testWidgets('email path validates required fields and submits credentials', (
    tester,
  ) async {
    String? submittedEmail;
    String? submittedPassword;
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          onSignIn: (email, password) async {
            submittedEmail = email;
            submittedPassword = password;
          },
          onResetPassword: (_) async {},
        ),
      ),
    );

    await tester.tap(find.text('ورود'));
    await tester.pump();
    expect(find.text('ایمیل را وارد کنید.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'ایمیل'), 'user@example.com');
    await tester.tap(find.text('ورود'));
    await tester.pump();
    expect(find.text('ایمیل و رمز عبور را وارد کنید.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'رمز عبور'), 'secret123');
    await tester.tap(find.text('ورود'));
    await tester.pumpAndSettle();

    expect(submittedEmail, 'user@example.com');
    expect(submittedPassword, 'secret123');
  });

  testWidgets('password reset requires email', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          onSignIn: (_, __) async {},
          onResetPassword: (_) async {},
        ),
      ),
    );

    await tester.tap(find.text('فراموشی رمز عبور'));
    await tester.pump();
    expect(
      find.text('برای بازیابی رمز، ایمیل حساب را وارد کنید.'),
      findsOneWidget,
    );
  });

  testWidgets('signup CTA switches to create-account mode without bogus sign-in link', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          onSignIn: (_, __) async {},
          onSignUp: (_, __, {displayName}) async {},
          onResetPassword: (_) async {},
        ),
      ),
    );

    expect(find.text('ساخت حساب جدید'), findsOneWidget);
    expect(find.text('حساب دارید؟ وارد شوید'), findsNothing);
    expect(find.text('قبلاً حساب ساخته‌اید؟ وارد شوید'), findsNothing);

    await tester.tap(find.text('ساخت حساب جدید'));
    await tester.pumpAndSettle();
    expect(find.text('ساخت حساب'), findsWidgets);
    expect(find.text('نام نمایشی (اختیاری)'), findsOneWidget);
    expect(find.text('قبلاً حساب ساخته‌اید؟ وارد شوید'), findsOneWidget);
    expect(find.text('ساخت حساب جدید'), findsNothing);
  });

  testWidgets('OTP-enabled login defaults to phone and hides password', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          onSignIn: (_, __) async {},
          onResetPassword: (_) async {},
          onRequestPhoneOtp: (_) async {},
          onVerifyPhoneOtp: (_, __, {displayName}) async {},
        ),
      ),
    );

    expect(find.text('ورود با پیامک'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'شماره موبایل'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'رمز عبور'), findsNothing);
    expect(find.text('ارسال کد ورود'), findsOneWidget);
    expect(find.text('ورود با ایمیل و رمز عبور'), findsOneWidget);
  });

  testWidgets('phone OTP path requests then verifies code', (tester) async {
    String? requestedPhone;
    String? verifiedPhone;
    String? verifiedCode;
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          onSignIn: (_, __) async {},
          onResetPassword: (_) async {},
          onRequestPhoneOtp: (phone) async {
            requestedPhone = phone;
          },
          onVerifyPhoneOtp: (phone, code, {displayName}) async {
            verifiedPhone = phone;
            verifiedCode = code;
          },
        ),
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'شماره موبایل'),
      '09121234567',
    );
    await tester.pump();
    expect(find.text('ارسال کد ورود'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'رمز عبور'), findsNothing);

    await tester.tap(find.text('ارسال کد ورود'));
    await tester.pumpAndSettle();
    expect(requestedPhone, '09121234567');
    expect(find.text('تأیید و ورود'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'کد پیامک'), '4242');
    await tester.tap(find.text('تأیید و ورود'));
    await tester.pumpAndSettle();
    expect(verifiedPhone, '09121234567');
    expect(verifiedCode, '4242');
  });

  testWidgets('can switch to email password then back to phone OTP', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          onSignIn: (_, __) async {},
          onResetPassword: (_) async {},
          onRequestPhoneOtp: (_) async {},
          onVerifyPhoneOtp: (_, __, {displayName}) async {},
        ),
      ),
    );

    await tester.tap(find.text('ورود با ایمیل و رمز عبور'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'ایمیل'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'رمز عبور'), findsOneWidget);
    expect(find.text('ورود با شماره موبایل و پیامک'), findsOneWidget);

    await tester.tap(find.text('ورود با شماره موبایل و پیامک'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'شماره موبایل'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'رمز عبور'), findsNothing);
  });
}
