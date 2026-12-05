import 'dart:math' as math;
import 'dart:ui';

/// Recognizes a single-stroke capital 'L' drawn from top-left -> bottom-left -> bottom-right.
abstract final class LGestureRecognizer {
  static bool isLetterL(List<Offset> rawPoints) {
    final points = _resampleBySpacing(rawPoints, minSpacing: 4.0);
    if (points.length < 6) return false;

    double minX = double.infinity;
    double maxX = double.negativeInfinity;
    double minY = double.infinity;
    double maxY = double.negativeInfinity;
    for (final p in points) {
      if (p.dx < minX) minX = p.dx;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dy > maxY) maxY = p.dy;
    }

    final width = maxX - minX;
    final height = maxY - minY;
    if (width < 32 || height < 44) return false;

    final start = points.first;
    final end = points.last;

    // Locate the bottom-left elbow: maximizes downward travel from start plus leftward closeness to end.
    var cornerIndex = -1;
    var bestScore = double.negativeInfinity;
    for (var i = 1; i < points.length - 1; i++) {
      final p = points[i];
      final score = (p.dy - start.dy) + (end.dx - p.dx);
      if (score > bestScore) {
        bestScore = score;
        cornerIndex = i;
      }
    }
    if (cornerIndex <= 1 || cornerIndex >= points.length - 2) return false;

    final corner = points[cornerIndex];
    final leg1 = corner - start;
    final leg2 = end - corner;

    // Leg 1 must go predominantly downward.
    if (leg1.dy < 36 || leg1.dy < height * 0.55) return false;
    if (leg1.dx.abs() > leg1.dy * 0.55) return false;

    // Leg 2 must go predominantly rightward.
    if (leg2.dx < 28 || leg2.dx < width * 0.55) return false;
    if (leg2.dy.abs() > leg2.dx * 0.55) return false;

    // Corner angle between vertical leg and horizontal leg should be roughly 90 deg (50..130 deg).
    final len1 = leg1.distance;
    final len2 = leg2.distance;
    if (len1 < 36 || len2 < 28) return false;
    final cosAngle = (leg1.dx * leg2.dx + leg1.dy * leg2.dy) / (len1 * len2);
    if (cosAngle.abs() > 0.65) return false;

    // Reject loops / scribbles: path length should stay close to |leg1| + |leg2|.
    var pathLength = 0.0;
    for (var i = 1; i < points.length; i++) {
      pathLength += (points[i] - points[i - 1]).distance;
    }
    if (pathLength > (len1 + len2) * 1.45) return false;

    // Ensure both legs are reasonably straight (not a 'C', 'U', or circle).
    final maxDev1 = _maxDistanceToSegment(points.sublist(0, cornerIndex + 1), start, corner);
    final maxDev2 = _maxDistanceToSegment(points.sublist(cornerIndex), corner, end);
    if (maxDev1 > math.max(18.0, len1 * 0.35)) return false;
    if (maxDev2 > math.max(18.0, len2 * 0.35)) return false;

    return true;
  }

  static List<Offset> _resampleBySpacing(
    List<Offset> points, {
    required double minSpacing,
  }) {
    if (points.isEmpty) return const [];
    final out = <Offset>[points.first];
    for (var i = 1; i < points.length; i++) {
      if ((points[i] - out.last).distance >= minSpacing || i == points.length - 1) {
        out.add(points[i]);
      }
    }
    return out;
  }

  static double _maxDistanceToSegment(
    List<Offset> segmentPoints,
    Offset a,
    Offset b,
  ) {
    final ab = b - a;
    final lenSq = ab.dx * ab.dx + ab.dy * ab.dy;
    if (lenSq == 0) return 0;
    var maxDist = 0.0;
    for (final p in segmentPoints) {
      final ap = p - a;
      final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / lenSq).clamp(0.0, 1.0);
      final proj = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
      final d = (p - proj).distance;
      if (d > maxDist) maxDist = d;
    }
    return maxDist;
  }
}

/// Detects hardware Volume button sequences inside a rolling time window.
class VolumePatternDetector {
  VolumePatternDetector({this.window = const Duration(milliseconds: 3500)});

  final Duration window;
  final List<({String direction, DateTime at})> _events = [];

  void reset() => _events.clear();

  /// Records a 'UP' or 'DOWN' volume button press and returns true if [pattern] matched.
  bool record(String direction, {required String pattern, DateTime? now}) {
    final timestamp = now ?? DateTime.now();
    _events.add((direction: direction, at: timestamp));
    _events.removeWhere((e) => timestamp.difference(e.at) > window);

    final matched = switch (pattern) {
      'Down ×3' => _endsWith(['DOWN', 'DOWN', 'DOWN']),
      'Up-Down-Up' => _endsWith(['UP', 'DOWN', 'UP']),
      'Any Volume ×5' => _events.length >= 5,
      _ => _endsWith(['DOWN', 'DOWN', 'DOWN']),
    };
    if (matched) {
      _events.clear();
    }
    return matched;
  }

  bool _endsWith(List<String> seq) {
    if (_events.length < seq.length) return false;
    final offset = _events.length - seq.length;
    for (var i = 0; i < seq.length; i++) {
      if (_events[offset + i].direction != seq[i]) return false;
    }
    return true;
  }
}
