import 'dart:math';
import '../models/detection_result.dart';

/// Analyses all frame detections and computes the score + hit order.
class Scorer {
  static const double _distanceThreshold = 0.15; // 15% of frame dimensions max distance

  /// Process all frame detections and return a [ScoringResult].
  ScoringResult score(List<List<DetectionResult>> allFrameDetections) {
    // Track fallen bottles: map from bottle ID → first frame it appeared fallen
    final Map<int, int> fallenBottleFirstFrame = {}; // bottleId → frameIndex
    final Map<int, List<double>> bottleIdToBbox = {}; // bottleId → representative bbox
    int nextId = 1;

    // Track all standing bottles seen so far for total bottle count estimation
    final Set<int> allBottleIds = {};

    for (final frameDetections in allFrameDetections) {
      final fallenInFrame =
          frameDetections.where((d) => d.isFallen).toList();
      final standingInFrame =
          frameDetections.where((d) => d.isBottle).toList();

      // Assign IDs to standing bottles (for total count)
      for (final det in standingInFrame) {
        final id = _findOrCreateId(det.bbox, bottleIdToBbox, nextId);
        if (id == nextId) nextId++;
        allBottleIds.add(id);
        det.objectId = id;
        // Update representative bbox with running average
        bottleIdToBbox[id] = _averageBbox(bottleIdToBbox[id], det.bbox);
      }

      // Assign IDs to fallen bottles and record first fall frame
      for (final det in fallenInFrame) {
        final id = _findOrCreateId(det.bbox, bottleIdToBbox, nextId);
        if (id == nextId) nextId++;
        allBottleIds.add(id);
        det.objectId = id;
        bottleIdToBbox[id] = _averageBbox(bottleIdToBbox[id], det.bbox);

        // Only record the FIRST time this bottle appears as fallen
        fallenBottleFirstFrame.putIfAbsent(id, () => det.frameIndex);
      }
    }

    // Sort hit events by the frame they first appeared fallen
    final sortedHits = fallenBottleFirstFrame.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));

    final hitOrder = sortedHits.asMap().entries.map((entry) {
      return HitEvent(
        bottleId: entry.value.key,
        frameIndex: entry.value.value,
        rank: entry.key + 1,
      );
    }).toList();

    return ScoringResult(
      totalScore: fallenBottleFirstFrame.length,
      totalBottles: max(allBottleIds.length, fallenBottleFirstFrame.length),
      hitOrder: hitOrder,
    );
  }

  /// Find the best matching existing bottle ID using centroid distance, or create a new one.
  int _findOrCreateId(
      List<double> bbox, Map<int, List<double>> existing, int nextId) {
    
    final cy = (bbox[0] + bbox[2]) / 2;
    final cx = (bbox[1] + bbox[3]) / 2;

    double bestDist = _distanceThreshold;
    int bestId = nextId; // default: new ID

    for (final entry in existing.entries) {
      final eBbox = entry.value;
      final eCy = (eBbox[0] + eBbox[2]) / 2;
      final eCx = (eBbox[1] + eBbox[3]) / 2;
      
      final dist = sqrt(pow(cx - eCx, 2) + pow(cy - eCy, 2));

      if (dist < bestDist) {
        bestDist = dist;
        bestId = entry.key;
      }
    }

    return bestId;
  }

  /// Running average of two bboxes (for stable tracking)
  List<double> _averageBbox(List<double>? existing, List<double> newBbox) {
    if (existing == null) return newBbox;
    return [
      (existing[0] + newBbox[0]) / 2,
      (existing[1] + newBbox[1]) / 2,
      (existing[2] + newBbox[2]) / 2,
      (existing[3] + newBbox[3]) / 2,
    ];
  }
}
