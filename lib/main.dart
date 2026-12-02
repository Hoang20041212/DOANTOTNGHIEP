import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'app.dart';
import 'core/app_dependencies.dart';
import 'core/performance/performance_probe.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  PerformanceProbe.start();
  usePathUrlStrategy();
  runApp(SocialCommerceApp(dependencies: AppDependencies.production()));
}
