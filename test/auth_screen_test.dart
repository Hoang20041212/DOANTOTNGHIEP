import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/app.dart';
import 'package:social_commerce_app/data/auth_controller.dart';
import 'package:social_commerce_app/screens/auth/forgot_password_screen.dart';
import 'package:social_commerce_app/screens/auth/reset_password_screen.dart';
import 'package:social_commerce_app/theme/app_theme.dart';

void main() {
  Future<void> setSize(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
  }

  Future<void> pumpAuthApp(
    WidgetTester tester, {
    Size size = const Size(800, 1100),
    bool authenticated = false,
  }) async {
    await setSize(tester, size);
    await tester.pumpWidget(
      SocialCommerceApp(startAuthenticated: authenticated),
    );
    await tester.pump();
  }

  Future<void> enterDemoLogin(WidgetTester tester) async {
    await tester.enterText(
      find.byKey(const ValueKey('login-identifier')),
      'demo@lume.vn',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login-password')),
      'Lume123!',
    );
  }

  Future<void> openRegister(WidgetTester tester) async {
    final link = find.byKey(const ValueKey('open-register'));
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('App without session shows Login through router guard', (
    tester,
  ) async {
    await pumpAuthApp(tester);
    expect(find.byKey(const ValueKey('unauthenticated-app')), findsOneWidget);
    expect(find.byKey(const ValueKey('login-screen')), findsOneWidget);
    expect(find.text('Dành cho bạn'), findsNothing);
  });

  testWidgets('Login Screen renders all primary actions', (tester) async {
    await pumpAuthApp(tester);
    expect(find.text('Chào mừng trở lại'), findsOneWidget);
    expect(find.byKey(const ValueKey('login-identifier')), findsOneWidget);
    expect(find.byKey(const ValueKey('login-password')), findsOneWidget);
    expect(find.byKey(const ValueKey('demo-account')), findsOneWidget);
  });

  testWidgets('Correct mock login opens MainScreen', (tester) async {
    await pumpAuthApp(tester);
    await enterDemoLogin(tester);
    await tester.tap(find.byKey(const ValueKey('login-submit')));
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byKey(const ValueKey('authenticated-app')), findsOneWidget);
    expect(find.text('Dành cho bạn'), findsOneWidget);
  });

  testWidgets('Wrong login shows friendly error', (tester) async {
    await pumpAuthApp(tester);
    await tester.enterText(
      find.byKey(const ValueKey('login-identifier')),
      'demo@lume.vn',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login-password')),
      'sai-mat-khau',
    );
    await tester.tap(find.byKey(const ValueKey('login-submit')));
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.byKey(const ValueKey('auth-error')), findsOneWidget);
    expect(find.text('Email hoặc mật khẩu không chính xác'), findsOneWidget);
  });

  testWidgets('Password visibility can be toggled', (tester) async {
    await pumpAuthApp(tester);
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('login-password-visibility')));
    await tester.pump();
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
  });

  testWidgets('Register Screen renders required fields', (tester) async {
    await pumpAuthApp(tester, size: const Size(800, 1400));
    await openRegister(tester);
    expect(find.byKey(const ValueKey('register-screen')), findsOneWidget);
    expect(find.byKey(const ValueKey('register-name')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('register-confirm-password')),
      findsOneWidget,
    );
  });

  testWidgets('Register validates empty fields and terms', (tester) async {
    await pumpAuthApp(tester, size: const Size(800, 1400));
    await openRegister(tester);
    final submit = find.byKey(const ValueKey('register-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump();

    expect(find.text('Tên hiển thị cần từ 2–50 ký tự'), findsOneWidget);
    expect(find.byKey(const ValueKey('terms-error')), findsOneWidget);
  });

  testWidgets('Register validates password confirmation mismatch', (
    tester,
  ) async {
    await pumpAuthApp(tester, size: const Size(800, 1400));
    await openRegister(tester);
    await tester.enterText(
      find.byKey(const ValueKey('register-password')),
      'Password123!',
    );
    await tester.enterText(
      find.byKey(const ValueKey('register-confirm-password')),
      'Password456!',
    );
    final submit = find.byKey(const ValueKey('register-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump();

    expect(find.text('Mật khẩu xác nhận không khớp'), findsOneWidget);
  });

  testWidgets('Password strength reacts to strong password', (tester) async {
    await pumpAuthApp(tester, size: const Size(800, 1400));
    await openRegister(tester);
    await tester.enterText(
      find.byKey(const ValueKey('register-password')),
      'Password123!',
    );
    await tester.pump();
    expect(find.text('Độ mạnh: Mạnh'), findsOneWidget);
  });

  testWidgets('Local registration automatically authenticates user', (
    tester,
  ) async {
    await pumpAuthApp(tester, size: const Size(800, 1500));
    await openRegister(tester);
    await tester.enterText(
      find.byKey(const ValueKey('register-name')),
      'Người dùng mới',
    );
    await tester.enterText(
      find.byKey(const ValueKey('register-username')),
      'nguoidung.moi',
    );
    await tester.enterText(
      find.byKey(const ValueKey('register-email')),
      'new@lume.vn',
    );
    await tester.enterText(
      find.byKey(const ValueKey('register-password')),
      'Newuser123!',
    );
    await tester.enterText(
      find.byKey(const ValueKey('register-confirm-password')),
      'Newuser123!',
    );
    await tester.tap(find.byKey(const ValueKey('register-terms')));
    final submit = find.byKey(const ValueKey('register-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const ValueKey('authenticated-app')), findsOneWidget);
    expect(find.text('Dành cho bạn'), findsOneWidget);
  });

  testWidgets('Forgot Password validates email', (tester) async {
    final controller = AuthController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ForgotPasswordScreen(controller: controller),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('forgot-submit')));
    await tester.pump();
    expect(find.text('Vui lòng nhập email'), findsOneWidget);
  });

  testWidgets('Forgot Password shows demo sent state', (tester) async {
    final controller = AuthController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ForgotPasswordScreen(controller: controller),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('forgot-email')),
      'demo@lume.vn',
    );
    await tester.tap(find.byKey(const ValueKey('forgot-submit')));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.byKey(const ValueKey('forgot-success')), findsOneWidget);
  });

  testWidgets('Reset Password validates weak and mismatched password', (
    tester,
  ) async {
    final controller = AuthController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ResetPasswordScreen(
          controller: controller,
          email: 'demo@lume.vn',
        ),
      ),
    );
    await tester.enterText(find.byKey(const ValueKey('reset-password')), 'abc');
    await tester.enterText(
      find.byKey(const ValueKey('reset-confirm-password')),
      'xyz',
    );
    await tester.tap(find.byKey(const ValueKey('reset-submit')));
    await tester.pump();
    expect(find.text('Mật khẩu cần ít nhất 8 ký tự'), findsOneWidget);
    expect(find.text('Mật khẩu xác nhận không khớp'), findsOneWidget);
  });

  testWidgets('Reset Password updates mock credential', (tester) async {
    final controller = AuthController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ResetPasswordScreen(
          controller: controller,
          email: 'demo@lume.vn',
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('reset-password')),
      'Password999!',
    );
    await tester.enterText(
      find.byKey(const ValueKey('reset-confirm-password')),
      'Password999!',
    );
    await tester.tap(find.byKey(const ValueKey('reset-submit')));
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.byKey(const ValueKey('reset-success')), findsOneWidget);
    final login = controller.login(
      identifier: 'demo@lume.vn',
      password: 'Password999!',
    );
    await tester.pump(const Duration(milliseconds: 450));
    expect(await login, isTrue);
  });

  testWidgets('Logout confirmation clears session and shows Login', (
    tester,
  ) async {
    await pumpAuthApp(tester, size: const Size(800, 1100), authenticated: true);
    await tester.tap(find.text('Cá nhân'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const ValueKey('settings-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final logout = find.byKey(const ValueKey('logout-button'));
    await tester.ensureVisible(logout);
    await tester.tap(logout);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const ValueKey('confirm-logout-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byKey(const ValueKey('login-screen')), findsOneWidget);
    expect(find.byKey(const ValueKey('authenticated-app')), findsNothing);
  });

  testWidgets('Back after Logout cannot return to MainScreen', (tester) async {
    await pumpAuthApp(tester, size: const Size(800, 1100), authenticated: true);
    await tester.tap(find.text('Cá nhân'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const ValueKey('settings-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final logout = find.byKey(const ValueKey('logout-button'));
    await tester.ensureVisible(logout);
    await tester.tap(logout);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('confirm-logout-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.binding.handlePopRoute();
    await tester.pump();

    expect(find.byKey(const ValueKey('login-screen')), findsOneWidget);
    expect(find.text('Dành cho bạn'), findsNothing);
  });

  testWidgets('Desktop Auth uses two-panel layout from 1100px', (tester) async {
    await pumpAuthApp(tester, size: const Size(1400, 900));
    expect(find.byKey(const ValueKey('auth-brand-panel')), findsOneWidget);
    expect(find.text('Kết nối.\nKhám phá.\nChia sẻ.'), findsOneWidget);
  });

  testWidgets('Mobile Login at 390px has no overflow', (tester) async {
    await pumpAuthApp(tester, size: const Size(390, 844));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const ValueKey('auth-brand-panel')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Login submit exposes loading state and disables button', (
    tester,
  ) async {
    await pumpAuthApp(tester);
    await enterDemoLogin(tester);
    await tester.tap(find.byKey(const ValueKey('login-submit')));
    await tester.pump(const Duration(milliseconds: 80));

    expect(find.byKey(const ValueKey('auth-loading')), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.byKey(const ValueKey('login-submit')),
    );
    expect(button.onPressed, isNull);
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('Google Login clearly shows OAuth placeholder', (tester) async {
    await pumpAuthApp(tester);
    final button = find.byKey(const ValueKey('google-login-button'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    expect(
      find.textContaining('Google Sign-In hiện là chức năng demo'),
      findsOneWidget,
    );
  });

  testWidgets('Facebook Login clearly shows OAuth placeholder', (tester) async {
    await pumpAuthApp(tester);
    final button = find.byKey(const ValueKey('facebook-login-button'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    expect(
      find.textContaining('Facebook Sign-In hiện là chức năng demo'),
      findsOneWidget,
    );
  });
}
