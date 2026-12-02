import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/app.dart';
import 'package:social_commerce_app/core/routing/app_routes.dart';
import 'package:social_commerce_app/data/auth_controller.dart';
import 'package:social_commerce_app/models/auth_user.dart';
import 'package:social_commerce_app/repositories/mock/mock_auth_repository.dart';

void main() {
  Future<void> pumpApp(
    WidgetTester tester, {
    required String initialRoute,
    bool authenticated = false,
    Size size = const Size(800, 1100),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      SocialCommerceApp(
        initialRoute: initialRoute,
        startAuthenticated: authenticated,
      ),
    );
    await tester.pump();
  }

  String? routeNameOf(WidgetTester tester, Finder finder) {
    final context = tester.element(finder);
    return ModalRoute.of(context)?.settings.name;
  }

  Future<void> login(WidgetTester tester) async {
    await tester.enterText(
      find.byKey(const ValueKey('login-identifier')),
      'demo@lume.vn',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login-password')),
      'Lume123!',
    );
    await tester.tap(find.byKey(const ValueKey('login-submit')));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
  }

  testWidgets('root URL is canonicalized to /login for guests', (tester) async {
    await pumpApp(tester, initialRoute: AppRoutes.root);

    final loginScreen = find.byKey(const ValueKey('login-screen'));
    expect(loginScreen, findsOneWidget);
    expect(routeNameOf(tester, loginScreen), AppRoutes.login);
  });

  testWidgets('auth pages have direct route names', (tester) async {
    await pumpApp(tester, initialRoute: AppRoutes.register);

    final registerScreen = find.byKey(const ValueKey('register-screen'));
    expect(registerScreen, findsOneWidget);
    expect(routeNameOf(tester, registerScreen), AppRoutes.register);
  });

  testWidgets('login replaces the restore spinner without a route change', (
    tester,
  ) async {
    final repository = _DelayedSessionRepository();
    final controller = AuthController(repository: repository);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      SocialCommerceApp(
        initialRoute: AppRoutes.login,
        authController: controller,
      ),
    );
    expect(find.byKey(const ValueKey('session-loading')), findsOneWidget);

    repository.completeRestore();
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const ValueKey('session-loading')), findsNothing);
    expect(find.byKey(const ValueKey('login-screen')), findsOneWidget);
  });

  testWidgets('protected deep link returns there after login', (tester) async {
    await pumpApp(tester, initialRoute: AppRoutes.user('profile_02'));

    final loginScreen = find.byKey(const ValueKey('login-screen'));
    expect(
      AppRoutes.normalize(routeNameOf(tester, loginScreen)),
      AppRoutes.login,
    );

    await login(tester);

    final profileScreen = find.byKey(const ValueKey('profile-screen'));
    expect(profileScreen, findsOneWidget);
    expect(routeNameOf(tester, profileScreen), '/users/profile_02');
    expect(find.text('Gia Huy'), findsWidgets);
  });

  testWidgets('authenticated profile deep link selects Profile', (
    tester,
  ) async {
    await pumpApp(
      tester,
      initialRoute: AppRoutes.user('profile_02'),
      authenticated: true,
    );

    final profileScreen = find.byKey(const ValueKey('profile-screen'));
    expect(profileScreen, findsOneWidget);
    expect(routeNameOf(tester, profileScreen), '/users/profile_02');
    expect(find.text('Gia Huy'), findsWidgets);
  });

  testWidgets('username alias canonicalizes to the user route', (tester) async {
    await pumpApp(tester, initialRoute: '/huyframes', authenticated: true);

    expect(find.text('Gia Huy'), findsWidgets);
    expect(
      routeNameOf(tester, find.byKey(const ValueKey('profile-screen'))),
      '/users/huyframes',
    );
  });

  testWidgets('legacy profile query canonicalizes to /users/:id', (
    tester,
  ) async {
    await pumpApp(
      tester,
      initialRoute: '${AppRoutes.profile}?id=profile_02',
      authenticated: true,
    );

    expect(find.text('Gia Huy'), findsWidgets);
    expect(
      routeNameOf(tester, find.byKey(const ValueKey('profile-screen'))),
      '/users/profile_02',
    );
  });

  testWidgets('legacy profile.php query opens the matching profile', (
    tester,
  ) async {
    await pumpApp(
      tester,
      initialRoute: '${AppRoutes.legacyProfile}?id=profile_02',
      authenticated: true,
    );

    expect(find.text('Gia Huy'), findsWidgets);
    expect(
      routeNameOf(tester, find.byKey(const ValueKey('profile-screen'))),
      '/users/profile_02',
    );
  });

  testWidgets('profile Home button returns to /home', (tester) async {
    await pumpApp(
      tester,
      initialRoute: AppRoutes.user('profile_01'),
      authenticated: true,
    );

    await tester.tap(find.byKey(const ValueKey('profile-home-button')));
    await tester.pump();

    final homeScreen = find.byKey(const ValueKey('home-screen'));
    expect(homeScreen, findsOneWidget);
    expect(routeNameOf(tester, homeScreen), AppRoutes.home);
  });

  testWidgets('Home without API dependencies does not expose demo profiles', (
    tester,
  ) async {
    await pumpApp(
      tester,
      initialRoute: AppRoutes.home,
      authenticated: true,
      size: const Size(1700, 1100),
    );

    expect(
      find.byKey(const ValueKey('home-suggestion-profile_03')),
      findsNothing,
    );
    expect(
      routeNameOf(tester, find.byKey(const ValueKey('home-screen'))),
      AppRoutes.home,
    );
  });

  testWidgets('Profile A to B creates distinct routes in browser stack', (
    tester,
  ) async {
    await pumpApp(
      tester,
      initialRoute: AppRoutes.user('profile_02'),
      authenticated: true,
      size: const Size(1700, 1100),
    );

    await tester.tap(
      find.byKey(const ValueKey('profile-suggestion-profile_03')),
    );
    await tester.pumpAndSettle();

    final profileB = find.byKey(const ValueKey('profile-screen-profile_03'));
    expect(profileB, findsOneWidget);
    expect(routeNameOf(tester, profileB), '/users/profile_03');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    final profileA = find.byKey(const ValueKey('profile-screen-profile_02'));
    expect(profileA, findsOneWidget);
    expect(routeNameOf(tester, profileA), '/users/profile_02');
  });

  testWidgets('Profile opened from Followers restores Profile A on Back', (
    tester,
  ) async {
    await pumpApp(
      tester,
      initialRoute: AppRoutes.user('profile_02'),
      authenticated: true,
    );

    await tester.tap(find.byKey(const ValueKey('profile-followers-stat')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('followers-screen')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('connection-profile_03')));
    await tester.pumpAndSettle();

    final profileB = find.byKey(const ValueKey('profile-screen-profile_03'));
    expect(profileB, findsOneWidget);
    expect(routeNameOf(tester, profileB), '/users/profile_03');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('followers-screen')), findsNothing);
    final profileA = find.byKey(const ValueKey('profile-screen-profile_02'));
    expect(profileA, findsOneWidget);
    expect(routeNameOf(tester, profileA), '/users/profile_02');
  });

  testWidgets('current user destination has a canonical user URL', (
    tester,
  ) async {
    await pumpApp(tester, initialRoute: AppRoutes.home, authenticated: true);

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();

    final profile = find.byKey(const ValueKey('profile-screen-profile_01'));
    expect(profile, findsOneWidget);
    expect(routeNameOf(tester, profile), '/users/profile_01');
  });

  testWidgets('invalid user id keeps its route and shows profile error', (
    tester,
  ) async {
    await pumpApp(
      tester,
      initialRoute: AppRoutes.user('invalid'),
      authenticated: true,
    );

    final profile = find.byKey(const ValueKey('profile-screen-invalid'));
    expect(profile, findsOneWidget);
    expect(routeNameOf(tester, profile), '/users/invalid');
    expect(find.text('Không tìm thấy người dùng'), findsOneWidget);
  });

  testWidgets('main navigation updates route and selected screen', (
    tester,
  ) async {
    await pumpApp(tester, initialRoute: AppRoutes.home, authenticated: true);

    await tester.tap(find.text('Khám phá'));
    await tester.pump();

    final app = find.byKey(const ValueKey('authenticated-app'));
    expect(routeNameOf(tester, app), AppRoutes.explore);
    expect(find.byKey(const ValueKey('explore-screen')), findsOneWidget);
  });

  testWidgets('unknown authenticated route renders a 404 page', (tester) async {
    await pumpApp(tester, initialRoute: '/khong/ton/tai', authenticated: true);

    final notFound = find.byKey(const ValueKey('not-found-screen'));
    expect(notFound, findsOneWidget);
    expect(routeNameOf(tester, notFound), '/khong/ton/tai');
  });
}

class _DelayedSessionRepository extends MockAuthRepository {
  _DelayedSessionRepository() : super();

  final Completer<AuthUser?> _restore = Completer<AuthUser?>();

  void completeRestore() => _restore.complete(null);

  @override
  Future<AuthUser?> getCurrentUser() => _restore.future;
}
