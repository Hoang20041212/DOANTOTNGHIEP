import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'app_routes.dart';
import '../../data/profile_controller.dart';
import '../../screens/profile/profile_screen.dart';

/// The single in-app entry point for opening a user profile by `User.id`.
abstract final class ProfileNavigation {
  static Future<void> open(
    BuildContext context, {
    required String userId,
    required ProfileController controller,
  }) async {
    final id = userId.trim();
    if (id.isEmpty) return;

    final location = AppRoutes.user(id);
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      final currentLocation = router.routeInformationProvider.value.uri
          .toString();
      if (currentLocation == location) {
        return;
      }

      final modalRoute = ModalRoute.of(context);
      if (modalRoute?.isCurrent == true &&
          modalRoute?.settings.name != currentLocation) {
        Navigator.of(context).pop();
        await Future<void>.delayed(Duration.zero);
      }

      await router.push<void>(location);
      return;
    }

    // Keep ProfileScreen reusable in isolated MaterialApp widget tests and
    // embeds. The production app always takes the GoRouter branch above.
    final currentRoute = ModalRoute.of(context)?.settings.name;
    if (currentRoute == location) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        settings: RouteSettings(name: location, arguments: id),
        builder: (_) => ProfileScreen(profileId: id, controller: controller),
      ),
    );
  }

  static String routeName(String userId) => AppRoutes.user(userId);
}
