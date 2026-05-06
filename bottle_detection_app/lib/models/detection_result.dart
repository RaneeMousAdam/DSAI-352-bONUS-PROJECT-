/// Represents a single object detection result from the TFLite model.
class DetectionResult {
  /// Class label: "Car", "bottle", or "fallen"
  final String label;

  /// Confidence score between 0.0 and 1.0
  final double confidence;

  /// Bounding box as [yMin, xMin, yMax, xMax] normalized 0–1
  final List<double> bbox;

  /// Frame index this detection belongs to
  final int frameIndex;

  /// Assigned bottle/car ID (set by scorer after grouping across frames)
  int? objectId;

  DetectionResult({
    required this.label,
    required this.confidence,
    required this.bbox,
    required this.frameIndex,
    this.objectId,
  });

  /// Returns the bounding box center as (cx, cy) normalized 0–1
  List<double> get center {
    final yMin = bbox[0];
    final xMin = bbox[1];
    final yMax = bbox[2];
    final xMax = bbox[3];
    return [(xMin + xMax) / 2, (yMin + yMax) / 2];
  }

  bool get isCar => label == 'Car';
  bool get isBottle => label == 'bottle';
  bool get isFallen => label == 'fallen';
  bool get isScoring => label == 'fallen'; // fallen bottles count as score

  @override
  String toString() =>
      'DetectionResult(label: $label, conf: ${confidence.toStringAsFixed(2)}, frame: $frameIndex)';
}

/// Stores scoring results after analysing all frames
class ScoringResult {
  final int totalScore;
  final int totalBottles;
  final List<HitEvent> hitOrder;

  const ScoringResult({
    required this.totalScore,
    required this.totalBottles,
    required this.hitOrder,
  });
}

/// A single bottle-hit event in the hit order
class HitEvent {
  final int bottleId;
  final int frameIndex;
  final int rank; // 1st, 2nd, 3rd …

  const HitEvent({
    required this.bottleId,
    required this.frameIndex,
    required this.rank,
  });
}
