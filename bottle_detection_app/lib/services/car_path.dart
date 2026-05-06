import 'package:image/image.dart' as img;

/// Tracks car positions across frames and provides path drawing utilities.
class CarPath {
  /// All car center positions (pixel coords) in frame order.
  /// Each entry is [x, y] in the frame's pixel space.
  final List<List<double>> _pathPoints = [];

  /// Frame width and height (set on first frame)
  int _frameWidth = 1;
  int _frameHeight = 1;

  void setFrameSize(int width, int height) {
    _frameWidth = width;
    _frameHeight = height;
  }

  /// Record car center for this frame from its normalized bbox [yMin,xMin,yMax,xMax].
  void recordCarPosition(List<double> bbox) {
    final cx = ((bbox[1] + bbox[3]) / 2) * _frameWidth;
    final cy = ((bbox[0] + bbox[2]) / 2) * _frameHeight;
    _pathPoints.add([cx, cy]);
  }

  /// Draw the accumulated car path trail onto [frame] using the `image` package.
  /// Uses a cyan polyline. Call after recording position for this frame.
  void drawPath(img.Image frame) {
    if (_pathPoints.length < 2) return;

    final trailColor = img.ColorRgb8(0, 220, 255); // cyan
    const trailWidth = 3;

    for (int i = 1; i < _pathPoints.length; i++) {
      final x0 = _pathPoints[i - 1][0].toInt();
      final y0 = _pathPoints[i - 1][1].toInt();
      final x1 = _pathPoints[i][0].toInt();
      final y1 = _pathPoints[i][1].toInt();

      // Draw thick line by offsetting by ±trailWidth/2
      for (int w = -trailWidth ~/ 2; w <= trailWidth ~/ 2; w++) {
        img.drawLine(frame,
            x1: x0 + w, y1: y0, x2: x1 + w, y2: y1, color: trailColor);
        img.drawLine(frame,
            x1: x0, y1: y0 + w, x2: x1, y2: y1 + w, color: trailColor);
      }
    }

    // Draw a small dot at each recorded position
    for (final pt in _pathPoints) {
      img.fillCircle(frame,
          x: pt[0].toInt(),
          y: pt[1].toInt(),
          radius: 4,
          color: img.ColorRgb8(0, 255, 200));
    }
  }

  void reset() => _pathPoints.clear();

  List<List<double>> get pathPoints => List.unmodifiable(_pathPoints);
}
