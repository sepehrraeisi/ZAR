import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/features/auth/login_screen.dart';

void main() {
  testWidgets('login validates required fields and submits credentials', (tester) async {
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
    expect(find.text('ایمیل یا موبایل و رمز عبور را وارد کنید.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'ایمیل یا موبایل'),
      'user@example.com',
    );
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
}
