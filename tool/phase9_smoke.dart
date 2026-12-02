import 'dart:convert';
import 'dart:io';

import 'package:social_commerce_app/core/api/api_client.dart';
import 'package:social_commerce_app/core/api/token_storage.dart';
import 'package:social_commerce_app/core/repositories/repository_models.dart';
import 'package:social_commerce_app/repositories/api/auth_repository_impl.dart';
import 'package:social_commerce_app/repositories/api/post_repository_impl.dart';

Future<void> main() async {
  const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000/api/v1',
  );
  final storage = MemoryTokenStorage();
  final client = ApiClient(tokenStorage: storage, baseUrl: baseUrl);
  final auth = AuthRepositoryImpl(client: client, storage: storage);
  final posts = PostRepositoryImpl(client);

  final loggedIn = await auth.login(
    const LoginInput(identifier: 'demo@lume.vn', password: 'Lume123!'),
  );
  final me = await auth.getCurrentUser();
  final initialFeed = await posts.getFeed();
  final marker = 'Phase 9 smoke ${DateTime.now().toUtc().toIso8601String()}';
  final created = await posts.createPost(CreatePostInput(content: marker));
  await posts.likePost(created.id);
  await posts.savePost(created.id);
  final comment = await posts.addComment(created.id, 'Smoke comment');

  final persistedAccess = await storage.readAccessToken();
  final persistedRefresh = await storage.readRefreshToken();
  final restoredStorage = MemoryTokenStorage(
    accessToken: persistedAccess,
    refreshToken: persistedRefresh,
  );
  final restoredClient = ApiClient(
    tokenStorage: restoredStorage,
    baseUrl: baseUrl,
  );
  final restoredAuth = AuthRepositoryImpl(
    client: restoredClient,
    storage: restoredStorage,
  );
  final restoredPosts = PostRepositoryImpl(restoredClient);
  final restoredUser = await restoredAuth.getCurrentUser();
  final persistedPost = await restoredPosts.getPost(created.id);

  stdout.writeln(
    jsonEncode({
      'login_user_id': loggedIn.id,
      'me_matches': me?.id == loggedIn.id,
      'initial_feed_count': initialFeed.items.length,
      'created_post_id': created.id,
      'comment_id': comment.id,
      'session_restored': restoredUser?.id == loggedIn.id,
      'post_persisted': persistedPost.content == marker,
    }),
  );
}
