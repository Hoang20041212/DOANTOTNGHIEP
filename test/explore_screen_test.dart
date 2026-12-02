import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/screens/explore/explore_screen.dart';
import 'package:social_commerce_app/theme/app_theme.dart';

void main() {
  Future<void> pumpExplore(WidgetTester tester, {required Size size}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const ExploreScreen(enableMockFixtures: true),
      ),
    );
    await tester.pump();
  }

  testWidgets('Explore renders search, topics and discovery grid', (
    tester,
  ) async {
    await pumpExplore(tester, size: const Size(1000, 1000));

    expect(find.byKey(const ValueKey('explore-screen')), findsOneWidget);
    expect(find.byKey(const ValueKey('explore-search-field')), findsOneWidget);
    expect(find.text('Đang được quan tâm'), findsOneWidget);
    expect(find.byKey(const ValueKey('explore-grid')), findsOneWidget);
  });

  testWidgets('Explore shows right sidebar from 1400px', (tester) async {
    await pumpExplore(tester, size: const Size(1600, 1000));

    expect(find.byKey(const ValueKey('explore-right-sidebar')), findsOneWidget);
    expect(find.text('Xu hướng hôm nay'), findsOneWidget);
  });

  testWidgets('Explore hides right sidebar below 1400px', (tester) async {
    await pumpExplore(tester, size: const Size(1200, 900));

    expect(find.byKey(const ValueKey('explore-right-sidebar')), findsNothing);
    expect(find.text('Creator bạn có thể thích'), findsOneWidget);
  });

  testWidgets('Explore mobile renders two-column grid without overflow', (
    tester,
  ) async {
    await pumpExplore(tester, size: const Size(390, 844));

    final grid = tester.widget<SliverGrid>(
      find.byKey(const ValueKey('explore-grid')),
    );
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;

    expect(delegate.crossAxisCount, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Explore topic chip can be selected', (tester) async {
    await pumpExplore(tester, size: const Size(1200, 900));

    await tester.tap(find.byKey(const ValueKey('explore-topic-Công nghệ')));
    await tester.pump(const Duration(milliseconds: 220));

    expect(
      find.byKey(const ValueKey('explore-topic-selected-Công nghệ')),
      findsOneWidget,
    );
  });

  testWidgets('Explore creator Follow button changes state', (tester) async {
    await pumpExplore(tester, size: const Size(900, 1000));

    await tester.tap(find.byKey(const ValueKey('creator-follow-creator_01')));
    await tester.pump();

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('creator-card-creator_01')),
        matching: find.text('Đã theo dõi'),
      ),
      findsOneWidget,
    );
  });
}
