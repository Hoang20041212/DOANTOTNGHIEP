import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

abstract final class PerformanceProbe {
  static const enabled = bool.fromEnvironment('PERFORMANCE_TRACE');
  static final Map<String, int> _builds = {};
  static final List<FrameTiming> _frames = [];
  static bool _started = false;

  static void start() {
    if (!enabled || _started) return;
    _started = true;
    SchedulerBinding.instance.addTimingsCallback(_recordFrames);
  }

  static void markBuild(String name) {
    if (!enabled) return;
    _builds.update(name, (value) => value + 1, ifAbsent: () => 1);
  }

  static void report(String label) {
    if (!enabled) return;
    final frames = List<FrameTiming>.of(_frames)
      ..sort((a, b) => a.totalSpan.compareTo(b.totalSpan));
    final averageMicros = frames.isEmpty
        ? 0
        : frames.fold<int>(
                0,
                (sum, frame) => sum + frame.totalSpan.inMicroseconds,
              ) ~/
              frames.length;
    final p95Micros = frames.isEmpty
        ? 0
        : frames[(frames.length * .95).floor().clamp(0, frames.length - 1)]
              .totalSpan
              .inMicroseconds;
    final slow = frames
        .where((frame) => frame.totalSpan > const Duration(microseconds: 16667))
        .length;
    debugPrint(
      '[Performance] $label frames=${frames.length} '
      'avg_ms=${(averageMicros / 1000).toStringAsFixed(2)} '
      'p95_ms=${(p95Micros / 1000).toStringAsFixed(2)} slow=$slow '
      'builds=$_builds',
    );
    _frames.clear();
    _builds.clear();
  }

  static void _recordFrames(List<FrameTiming> timings) {
    _frames.addAll(timings);
    if (_frames.length >= 120) report('rolling');
  }
}
