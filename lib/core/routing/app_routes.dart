class AppRoutes {
  const AppRoutes._();

  static const root = '/';

  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';
  static const resetPassword = '/reset-password';

  static const home = '/home';
  static const explore = '/explore';
  static const shop = '/shop';
  static const messages = '/messages';
  static const paymentResult = '/payment/result';
  static const userPattern = '/users/:userId';
  static const postPattern = '/post/:postId';
  static const hashtagPattern = '/hashtag/:name';
  static const productPattern = '/product/:productId';
  static const shopPattern = '/shop/:shopId';

  // Backward-compatible aliases. Profile URLs are canonicalized to /users/:id.
  static const profile = '/profile';
  static const legacyProfile = '/profile.php';

  static const mainPaths = <String>[home, explore, shop, messages, profile];

  static String normalize(String? routeName) {
    final uri = Uri.tryParse(routeName ?? root);
    var path = uri?.path ?? root;
    if (path.isEmpty) path = root;
    if (!path.startsWith('/')) path = '/$path';
    if (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    return path;
  }

  static bool isAuthPath(String path) => switch (normalize(path)) {
    login || register || forgotPassword || resetPassword => true,
    _ => false,
  };

  static int? mainIndex(String path) {
    final index = mainPaths.indexOf(normalize(path));
    return index < 0 ? null : index;
  }

  static String mainPath(int index) => mainPaths[index];

  static String user(String id) =>
      Uri(pathSegments: <String>['users', id.trim()]).toString();

  static String profileById(String id) => user(id);

  static String post(String id) => '/post/${Uri.encodeComponent(id)}';
  static String hashtag(String name) =>
      '/hashtag/${Uri.encodeComponent(name.replaceFirst('#', ''))}';
  static String product(String id) => '/product/${Uri.encodeComponent(id)}';
  static String shopDetail(String id) => '/shop/${Uri.encodeComponent(id)}';

  static bool isDiscoveryTarget(String path) {
    final segments = Uri(path: normalize(path)).pathSegments;
    return segments.length == 2 &&
        const {'post', 'hashtag', 'product', 'shop'}.contains(segments.first) &&
        segments.last.isNotEmpty;
  }

  static String profileByUsername(String username) {
    final clean = username.trim().replaceFirst(RegExp(r'^@'), '');
    return '/${Uri.encodeComponent(clean)}';
  }

  static bool isUsernameProfilePath(String path) {
    final normalized = normalize(path);
    if (normalized == root ||
        normalized == legacyProfile ||
        mainPaths.contains(normalized)) {
      return false;
    }
    if (isAuthPath(normalized)) return false;
    final segments = Uri(path: normalized).pathSegments;
    return segments.length == 1 &&
        RegExp(r'^[a-zA-Z0-9._]+$').hasMatch(segments.single);
  }

  static bool isProfilePath(String path) {
    final normalized = normalize(path);
    return isUserPath(normalized) ||
        normalized == profile ||
        normalized == legacyProfile ||
        isUsernameProfilePath(normalized);
  }

  static bool isUserPath(String path) {
    final segments = Uri(path: normalize(path)).pathSegments;
    return segments.length == 2 &&
        segments.first == 'users' &&
        segments.last.isNotEmpty;
  }

  static String resetPasswordFor(String email) => Uri(
    path: resetPassword,
    queryParameters: <String, String>{'email': email},
  ).toString();
}
