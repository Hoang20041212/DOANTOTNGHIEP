import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/data/profile_controller.dart';
import 'package:social_commerce_app/screens/profile/edit_profile_screen.dart';
import 'package:social_commerce_app/screens/profile/followers_screen.dart';
import 'package:social_commerce_app/screens/profile/profile_screen.dart';
import 'package:social_commerce_app/screens/profile/settings_screen.dart';
import 'package:social_commerce_app/theme/app_theme.dart';

void main() {
  Future<ProfileController> pumpProfile(
    WidgetTester tester, {
    Size size = const Size(1000, 1100),
    String? profileId,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = ProfileController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ProfileScreen(
          profileId: profileId,
          controller: controller,
          enableMockFixtures: true,
        ),
      ),
    );
    await tester.pump();
    return controller;
  }

  testWidgets('Own Profile renders personal actions and posts', (tester) async {
    await pumpProfile(tester);

    expect(find.byKey(const ValueKey('profile-screen')), findsOneWidget);
    expect(find.text('Minh Anh'), findsWidgets);
    expect(find.byKey(const ValueKey('edit-profile-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-post-list')), findsOneWidget);
  });

  testWidgets('Other Profile renders follow and message actions', (
    tester,
  ) async {
    await pumpProfile(tester, profileId: 'profile_02');

    expect(find.text('Gia Huy'), findsWidgets);
    expect(find.byKey(const ValueKey('follow-profile-button')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('message-profile-button')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('edit-profile-button')), findsNothing);
  });

  testWidgets('Follow button toggles and followers count updates', (
    tester,
  ) async {
    final controller = await pumpProfile(tester, profileId: 'profile_02');
    final before = controller.profileById('profile_02').followersCount;

    await tester.tap(find.byKey(const ValueKey('follow-profile-button')));
    await tester.pump(const Duration(milliseconds: 200));

    expect(controller.profileById('profile_02').isFollowing, isFalse);
    expect(controller.profileById('profile_02').followersCount, before - 1);
    expect(find.text('Theo dõi'), findsWidgets);
  });

  testWidgets('Profile tabs can switch to About', (tester) async {
    await pumpProfile(tester);
    final tab = find.byKey(const ValueKey('profile-tab-about'));
    await tester.ensureVisible(tab);
    await tester.tap(tab);
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Tham gia Tháng 4, 2024'), findsOneWidget);
    expect(find.text('Lifestyle Creator'), findsOneWidget);
  });

  testWidgets('Media tab renders grid and opens preview', (tester) async {
    await pumpProfile(tester);
    final tab = find.byKey(const ValueKey('profile-tab-media'));
    await tester.ensureVisible(tab);
    await tester.tap(tab);
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byKey(const ValueKey('profile-media-grid')), findsOneWidget);
    final media = find.byKey(
      const ValueKey('profile-media-profile_01_media_0'),
    );
    await tester.tap(media);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const ValueKey('profile-media-preview')), findsOneWidget);
  });

  testWidgets('Shop tab renders creator products', (tester) async {
    await pumpProfile(tester);
    final tab = find.byKey(const ValueKey('profile-tab-shop'));
    await tester.ensureVisible(tab);
    await tester.tap(tab);
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byKey(const ValueKey('profile-shop-grid')), findsOneWidget);
    expect(find.text('3 sản phẩm · 4.9 ★'), findsOneWidget);
  });

  testWidgets('Edit Profile opens from own Profile', (tester) async {
    await pumpProfile(tester);
    await tester.tap(find.byKey(const ValueKey('edit-profile-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byKey(const ValueKey('edit-profile-screen')), findsOneWidget);
  });

  testWidgets('Saving Edit Profile updates local profile immediately', (
    tester,
  ) async {
    final controller = await pumpProfile(tester);
    await tester.tap(find.byKey(const ValueKey('edit-profile-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.enterText(
      find.byKey(const ValueKey('edit-profile-name')),
      'Minh Anh Mới',
    );
    await tester.enterText(
      find.byKey(const ValueKey('edit-profile-username')),
      'minhanh.moi',
    );
    await tester.enterText(
      find.byKey(const ValueKey('edit-profile-bio')),
      'Bio vừa được cập nhật trên Lume.',
    );
    await tester.enterText(
      find.byKey(const ValueKey('edit-profile-location')),
      'Hà Nội',
    );
    await tester.enterText(
      find.byKey(const ValueKey('edit-profile-website')),
      'lume.me/minhanhmoi',
    );
    await tester.tap(find.byKey(const ValueKey('save-profile-button')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 350));

    expect(controller.currentProfile.displayName, 'Minh Anh Mới');
    expect(controller.currentProfile.username, '@minhanh.moi');
    expect(controller.currentProfile.location, 'Hà Nội');
    expect(find.text('Minh Anh Mới'), findsWidgets);
  });

  testWidgets('Edit Profile validates username spaces', (tester) async {
    final controller = ProfileController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: EditProfileScreen(
          controller: controller,
          profile: controller.currentProfile,
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('edit-profile-username')),
      'ten khong hop le',
    );
    await tester.tap(find.byKey(const ValueKey('save-profile-button')));
    await tester.pump();

    expect(find.text('Username không được chứa khoảng trắng'), findsOneWidget);
    expect(find.byKey(const ValueKey('edit-profile-screen')), findsOneWidget);
  });

  testWidgets('Mock avatar selection persists after save', (tester) async {
    final controller = ProfileController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: EditProfileScreen(
          controller: controller,
          profile: controller.currentProfile,
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('change-avatar-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('avatar-option-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-profile-button')));
    await tester.pump(const Duration(milliseconds: 200));

    expect(controller.currentProfile.avatarUrl, contains('img=48'));
  });

  testWidgets('Followers stat opens Followers screen', (tester) async {
    await pumpProfile(tester);
    final stat = find.byKey(const ValueKey('profile-followers-stat'));
    await tester.ensureVisible(stat);
    await tester.tap(stat);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byKey(const ValueKey('followers-screen')), findsOneWidget);
    expect(find.text('Người theo dõi'), findsWidgets);
  });

  testWidgets('Followers local search filters users', (tester) async {
    final controller = ProfileController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: FollowersScreen(
          controller: controller,
          profileId: controller.currentUserId,
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('followers-search')),
      'Gia Huy',
    );
    await tester.pump();

    expect(find.text('Gia Huy'), findsWidgets);
    expect(find.text('Hà My'), findsNothing);
  });

  testWidgets('Followers search shows empty state', (tester) async {
    final controller = ProfileController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: FollowersScreen(
          controller: controller,
          profileId: controller.currentUserId,
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('followers-search')),
      'không tồn tại 123',
    );
    await tester.pump();

    expect(find.text('Không tìm thấy người dùng'), findsOneWidget);
  });

  testWidgets('Desktop Profile shows right sidebar from 1400px', (
    tester,
  ) async {
    await pumpProfile(tester, size: const Size(1600, 1000));
    expect(find.byKey(const ValueKey('profile-right-sidebar')), findsOneWidget);
  });

  testWidgets('Profile hides right sidebar below 1400px', (tester) async {
    await pumpProfile(tester, size: const Size(1200, 900));
    expect(find.byKey(const ValueKey('profile-right-sidebar')), findsNothing);
  });

  testWidgets('Profile at 390px has no horizontal overflow', (tester) async {
    await pumpProfile(tester, size: const Size(390, 844));
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Settings renders and local toggle changes', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const SettingsScreen()),
    );

    expect(find.byKey(const ValueKey('settings-screen')), findsOneWidget);
    expect(find.text('Push notifications'), findsOneWidget);
    expect(find.text('Chưa cấu hình'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('settings-enable-push-button')),
      findsNothing,
    );
    final toggle = find.byKey(const ValueKey('settings-push-toggle'));
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    await tester.tap(toggle);
    await tester.pump();
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
  });
}
