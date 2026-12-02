import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/app.dart';

void main() {
  testWidgets('renders home feed and navigation', (tester) async {
    await tester.pumpWidget(const SocialCommerceApp(startAuthenticated: true));

    expect(find.text('lume'), findsOneWidget);
    expect(find.text('Dành cho bạn'), findsOneWidget);
    expect(find.text('Trang chủ'), findsOneWidget);
    expect(find.text('Khám phá'), findsOneWidget);
    expect(find.text('Shop'), findsOneWidget);
    expect(find.text('Tin nhắn'), findsOneWidget);
    expect(find.text('Cá nhân'), findsOneWidget);
  });

  testWidgets('shows home right sidebar on large desktop', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1600, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const SocialCommerceApp(startAuthenticated: true));

    expect(find.text('Xu hướng'), findsOneWidget);
    expect(find.text('Gợi ý cho bạn'), findsOneWidget);
    expect(find.text('Khám phá Shop'), findsOneWidget);
  });

  testWidgets('hides home right sidebar below desktop breakpoint', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const SocialCommerceApp(startAuthenticated: true));

    expect(find.text('Xu hướng'), findsNothing);
    expect(find.text('Dành cho bạn'), findsOneWidget);
  });
}
