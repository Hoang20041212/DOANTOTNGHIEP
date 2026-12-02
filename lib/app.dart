import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core/app_dependencies.dart';
import 'core/routing/app_routes.dart';
import 'data/auth_controller.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/reset_password_screen.dart';
import 'screens/main/main_screen.dart';
import 'screens/shop/payment_result_screen.dart';
import 'screens/explore/deep_link_target_screens.dart';
import 'theme/app_theme.dart';

class SocialCommerceApp extends StatefulWidget {
  const SocialCommerceApp({
    super.key,
    this.startAuthenticated = false,
    this.dependencies,
    this.authController,
    this.initialRoute,
  }) : assert(
         dependencies == null || authController == null,
         'Pass either dependencies or authController, not both.',
       );

  final bool startAuthenticated;
  final AppDependencies? dependencies;
  final AuthController? authController;
  final String? initialRoute;

  @override
  State<SocialCommerceApp> createState() => _SocialCommerceAppState();
}

class _SocialCommerceAppState extends State<SocialCommerceApp> {
  late final AuthController _authController;
  late final bool _ownsController;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    GoRouter.optionURLReflectsImperativeAPIs = true;
    _ownsController =
        widget.dependencies == null && widget.authController == null;
    _authController =
        widget.authController ??
        widget.dependencies?.authController ??
        AuthController(startAuthenticated: widget.startAuthenticated);
    _router = GoRouter(
      initialLocation: widget.initialRoute,
      overridePlatformDefaultLocation: widget.initialRoute != null,
      refreshListenable: _authController,
      redirect: _redirect,
      routes: [
        GoRoute(
          path: AppRoutes.root,
          pageBuilder: (context, state) => _page(
            state,
            const Scaffold(
              key: ValueKey('session-loading'),
              body: Center(child: CircularProgressIndicator()),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.login,
          pageBuilder: (context, state) => _page(
            state,
            _authRoute(LoginScreen(controller: _authController)),
          ),
        ),
        GoRoute(
          path: AppRoutes.register,
          pageBuilder: (context, state) => _page(
            state,
            _authRoute(RegisterScreen(controller: _authController)),
          ),
        ),
        GoRoute(
          path: AppRoutes.forgotPassword,
          pageBuilder: (context, state) => _page(
            state,
            _authRoute(ForgotPasswordScreen(controller: _authController)),
          ),
        ),
        GoRoute(
          path: AppRoutes.resetPassword,
          pageBuilder: (context, state) =>
              _page(state, _authRoute(_resetPasswordScreen(state.uri))),
        ),
        _mainRoute(AppRoutes.home, 0),
        _mainRoute(AppRoutes.explore, 1),
        _mainRoute(AppRoutes.shop, 2),
        _mainRoute(AppRoutes.messages, 3),
        GoRoute(
          path: AppRoutes.userPattern,
          pageBuilder: (context, state) => _mainPage(
            context,
            state,
            selectedIndex: 4,
            profileId: state.pathParameters['userId'],
            stackable: true,
          ),
        ),
        GoRoute(
          path: AppRoutes.profile,
          redirect: (context, state) => _canonicalProfileRoute(state.uri),
        ),
        GoRoute(
          path: AppRoutes.legacyProfile,
          redirect: (context, state) => _canonicalProfileRoute(state.uri),
        ),
        GoRoute(
          path: AppRoutes.paymentResult,
          pageBuilder: (context, state) {
            final paymentId = state.uri.queryParameters['payment_id'] ?? '';
            final dependencies = widget.dependencies;
            if (paymentId.isEmpty || dependencies == null) {
              return _page(
                state,
                _NotFoundScreen(onHome: () => context.go(AppRoutes.home)),
              );
            }
            return _page(
              state,
              PaymentResultScreen(
                paymentId: paymentId,
                paymentRepository: dependencies.paymentRepository,
                orderRepository: dependencies.orderRepository,
              ),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.postPattern,
          pageBuilder: (context, state) => _targetPage(
            state,
            (dependencies) => PostRouteScreen(
              id: state.pathParameters['postId']!,
              dependencies: dependencies,
              onOpenProfile: (id) => context.push(AppRoutes.user(id)),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.hashtagPattern,
          pageBuilder: (context, state) => _targetPage(
            state,
            (dependencies) => HashtagRouteScreen(
              name: state.pathParameters['name']!,
              dependencies: dependencies,
              onOpenProfile: (id) => context.push(AppRoutes.user(id)),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.productPattern,
          pageBuilder: (context, state) => _targetPage(
            state,
            (dependencies) => ProductRouteScreen(
              id: state.pathParameters['productId']!,
              dependencies: dependencies,
              onOpenProfile: (id) => context.push(AppRoutes.user(id)),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.shopPattern,
          pageBuilder: (context, state) => _targetPage(
            state,
            (dependencies) => ShopRouteScreen(
              id: state.pathParameters['shopId']!,
              dependencies: dependencies,
              onOpenProfile: (id) => context.push(AppRoutes.user(id)),
              onOpenProduct: (id) => context.push(AppRoutes.product(id)),
            ),
          ),
        ),
        GoRoute(
          path: '/:username',
          redirect: (context, state) =>
              AppRoutes.user(state.pathParameters['username']!),
        ),
      ],
      errorPageBuilder: (context, state) => NoTransitionPage<void>(
        key: state.pageKey,
        name: state.uri.toString(),
        child: _SessionRestoreGate(
          controller: _authController,
          child: _NotFoundScreen(onHome: () => context.go(AppRoutes.home)),
        ),
      ),
    );
    _authController.restoreSession();
  }

  @override
  void dispose() {
    _router.dispose();
    if (_ownsController) _authController.dispose();
    super.dispose();
  }

  String? _redirect(BuildContext context, GoRouterState state) {
    if (_authController.isRestoring) return null;

    final path = AppRoutes.normalize(state.uri.path);
    final authenticated = _authController.isAuthenticated;
    final authPath = AppRoutes.isAuthPath(path);

    if (path == AppRoutes.root) {
      return authenticated ? AppRoutes.home : AppRoutes.login;
    }

    if (!authenticated && !authPath) {
      final from =
          AppRoutes.mainIndex(path) != null ||
              AppRoutes.isProfilePath(path) ||
              AppRoutes.isDiscoveryTarget(path)
          ? state.uri.toString()
          : null;
      return Uri(
        path: AppRoutes.login,
        queryParameters: from == null ? null : <String, String>{'from': from},
      ).toString();
    }

    if (authenticated && authPath) {
      return _safeRouteAfterLogin(state.uri.queryParameters['from']) ??
          AppRoutes.home;
    }

    return null;
  }

  String? _safeRouteAfterLogin(String? rawRoute) {
    if (rawRoute == null || rawRoute.isEmpty || rawRoute.startsWith('//')) {
      return null;
    }
    final uri = Uri.tryParse(rawRoute);
    if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
    return AppRoutes.mainIndex(uri.path) != null ||
            AppRoutes.isProfilePath(uri.path) ||
            AppRoutes.normalize(uri.path) == AppRoutes.paymentResult ||
            AppRoutes.isDiscoveryTarget(uri.path)
        ? uri.toString()
        : null;
  }

  String _canonicalProfileRoute(Uri uri) {
    final requestedId = uri.queryParameters['id']?.trim();
    final currentUserId = _authController.currentUser?.id.trim();
    final userId = requestedId?.isNotEmpty == true
        ? requestedId!
        : currentUserId;
    return userId == null || userId.isEmpty
        ? AppRoutes.home
        : AppRoutes.user(userId);
  }

  GoRoute _mainRoute(String path, int selectedIndex) => GoRoute(
    path: path,
    pageBuilder: (context, state) =>
        _mainPage(context, state, selectedIndex: selectedIndex),
  );

  NoTransitionPage<void> _mainPage(
    BuildContext context,
    GoRouterState state, {
    required int selectedIndex,
    String? profileId,
    bool stackable = false,
  }) => NoTransitionPage<void>(
    key: stackable ? state.pageKey : const ValueKey('main-route'),
    name: state.uri.toString(),
    child: _SessionRestoreGate(
      controller: _authController,
      child: _mainScreen(context, selectedIndex, profileId: profileId),
    ),
  );

  NoTransitionPage<void> _page(GoRouterState state, Widget child) =>
      NoTransitionPage<void>(
        key: state.pageKey,
        name: state.uri.toString(),
        child: _SessionRestoreGate(controller: _authController, child: child),
      );

  NoTransitionPage<void> _targetPage(
    GoRouterState state,
    Widget Function(AppDependencies) builder,
  ) {
    final dependencies = widget.dependencies;
    return _page(
      state,
      dependencies == null
          ? _NotFoundScreen(onHome: () {})
          : builder(dependencies),
    );
  }

  Widget _authRoute(Widget child) =>
      KeyedSubtree(key: const ValueKey('unauthenticated-app'), child: child);

  Widget _resetPasswordScreen(Uri uri) {
    final email = uri.queryParameters['email']?.trim() ?? '';
    if (email.isEmpty) {
      return ForgotPasswordScreen(controller: _authController);
    }
    return ResetPasswordScreen(controller: _authController, email: email);
  }

  Widget _mainScreen(
    BuildContext context,
    int selectedIndex, {
    String? profileId,
  }) => MainScreen(
    key: const ValueKey('authenticated-app'),
    initialIndex: selectedIndex,
    onDestinationSelected: (index) {
      if (index == 4) {
        final userId = _authController.currentUser?.id;
        context.go(
          userId == null || userId.isEmpty
              ? AppRoutes.profile
              : AppRoutes.profileById(userId),
        );
        return;
      }
      context.go(AppRoutes.mainPath(index));
    },
    onLogout: () async {
      await widget.dependencies?.pushNotificationService
          .unregisterCurrentDevice();
      _authController.logout();
    },
    authController: _authController,
    userRepository: widget.dependencies?.userRepository,
    postRepository: widget.dependencies?.postRepository,
    mediaRepository: widget.dependencies?.mediaRepository,
    momentRepository: widget.dependencies?.momentRepository,
    chatRepository: widget.dependencies?.chatRepository,
    chatRealtimeService: widget.dependencies?.chatRealtimeService,
    shopRepository: widget.dependencies?.shopRepository,
    cartRepository: widget.dependencies?.cartRepository,
    addressRepository: widget.dependencies?.addressRepository,
    orderRepository: widget.dependencies?.orderRepository,
    paymentRepository: widget.dependencies?.paymentRepository,
    exploreRepository: widget.dependencies?.exploreRepository,
    notificationRepository: widget.dependencies?.notificationRepository,
    pushNotificationService: widget.dependencies?.pushNotificationService,
    profileId: profileId,
    onProfileSelected: (userId) => context.push(AppRoutes.user(userId)),
    onShopSelected: (shopId) => context.push(AppRoutes.shopDetail(shopId)),
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Lume',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      routerConfig: _router,
    );
  }
}

class _SessionRestoreGate extends StatelessWidget {
  const _SessionRestoreGate({required this.controller, required this.child});

  final AuthController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => controller.isRestoring
          ? const Scaffold(
              key: ValueKey('session-loading'),
              body: Center(child: CircularProgressIndicator()),
            )
          : child,
    );
  }
}

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen({required this.onHome});

  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('not-found-screen'),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('404', style: Theme.of(context).textTheme.displayLarge),
            const SizedBox(height: 12),
            const Text('Trang bạn tìm không tồn tại.'),
            const SizedBox(height: 20),
            FilledButton(onPressed: onHome, child: const Text('Về trang chủ')),
          ],
        ),
      ),
    );
  }
}
