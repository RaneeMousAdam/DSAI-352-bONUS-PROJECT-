import 'dart:io';
import 'package:image/image.dart' as img;
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:path_provider/path_provider.dart';
import 'package:gallery_saver_plus/gallery_saver.dart';
import '../models/detection_result.dart';
import 'detector.dart';
import 'scorer.dart';
import 'car_path.dart';

/// Colours for drawing bounding boxes
final _colorStanding = img.ColorRgb8(50, 220, 50);   // green
final _colorFallen   = img.ColorRgb8(220, 50, 50);    // red
final _colorCar      = img.ColorRgb8(50, 120, 255);   // blue
final _colorLabel    = img.ColorRgb8(255, 255, 255);  // white text bg box

typedef ProgressCallback = void Function(int current, int total, String status);

/// Full video annotation pipeline:
///   extract frames → detect → annotate → reassemble → save to gallery
class VideoAnnotator {
  final ProgressCallback onProgress;

  VideoAnnotator({required this.onProgress});

  Future<AnnotationResult> process(String videoPath) async {
    final tempDir = await getTemporaryDirectory();
    final sessionId = DateTime.now().millisecondsSinceEpoch.toString();
    final rawFramesDir = Directory('${tempDir.path}/frames_raw_$sessionId');
    final annFramesDir = Directory('${tempDir.path}/frames_ann_$sessionId');
    await rawFramesDir.create(recursive: true);
    await annFramesDir.create(recursive: true);

    try {
      // ── Step 1: Extract frames ───────────────────────────────────────────
      onProgress(0, 1, 'Extracting frames...');
      final fps = await _getVideoFps(videoPath);
      final extractCmd =
          '-i "$videoPath" -vf "fps=$fps" "${rawFramesDir.path}/frame_%05d.png"';
      final extractSession = await FFmpegKit.execute(extractCmd);
      final extractRc = await extractSession.getReturnCode();
      if (!ReturnCode.isSuccess(extractRc)) {
        throw Exception('FFmpeg frame extraction failed');
      }

      final rawFrames = rawFramesDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.png'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

      if (rawFrames.isEmpty) {
        throw Exception('No frames extracted from video');
      }

      // ── Step 2: Detect + Annotate each frame ────────────────────────────
      final detector = Detector();
      await detector.initialize();
      final scorer = Scorer();
      final carPath = CarPath();
      final allDetections = <List<DetectionResult>>[];

      for (int i = 0; i < rawFrames.length; i++) {
        onProgress(i + 1, rawFrames.length, 'Detecting frame ${i + 1} / ${rawFrames.length}');

        final bytes = await rawFrames[i].readAsBytes();
        final frame = img.decodePng(bytes);
        if (frame == null) continue;

        carPath.setFrameSize(frame.width, frame.height);
        final detections = await detector.detectFrame(frame, i);
        allDetections.add(detections);

        // Record car position for path
        final carDet = detections.where((d) => d.isCar).toList();
        if (carDet.isNotEmpty) carPath.recordCarPosition(carDet.first.bbox);

        // Draw bounding boxes and labels
        _annotateFrame(frame, detections, i, allDetections);

        // Draw car path so far
        carPath.drawPath(frame);

        // Save annotated frame
        final outFile = File('${annFramesDir.path}/frame_${i.toString().padLeft(5, '0')}.png');
        await outFile.writeAsBytes(img.encodePng(frame));
      }

      detector.dispose();

      // ── Step 3: Score ────────────────────────────────────────────────────
      onProgress(rawFrames.length, rawFrames.length, 'Computing score...');
      final scoringResult = scorer.score(allDetections);

      // ── Step 4: Reassemble video ─────────────────────────────────────────
      onProgress(rawFrames.length, rawFrames.length, 'Building output video...');
      final outputPath = '${tempDir.path}/annotated_$sessionId.mp4';
      final reassembleCmd =
          '-framerate $fps -i "${annFramesDir.path}/frame_%05d.png" '
          '-c:v libx264 -pix_fmt yuv420p "$outputPath"';
      final reassembleSession = await FFmpegKit.execute(reassembleCmd);
      final reassembleRc = await reassembleSession.getReturnCode();
      if (!ReturnCode.isSuccess(reassembleRc)) {
        throw Exception('FFmpeg video reassembly failed');
      }

      // ── Step 5: Save to gallery ──────────────────────────────────────────
      onProgress(rawFrames.length, rawFrames.length, 'Saving to gallery...');
      await GallerySaver.saveVideo(outputPath, albumName: 'BottleDetection');

      return AnnotationResult(
        outputVideoPath: outputPath,
        scoringResult: scoringResult,
        totalFrames: rawFrames.length,
      );
    } finally {
      // Clean up temp frame directories
      _safeDelete(rawFramesDir);
      _safeDelete(annFramesDir);
    }
  }

  /// Draw boxes + labels on a single frame
  void _annotateFrame(
    img.Image frame,
    List<DetectionResult> detections,
    int frameIndex,
    List<List<DetectionResult>> allDetections,
  ) {
    for (final det in detections) {
      final yMin = (det.bbox[0] * frame.height).toInt().clamp(0, frame.height - 1);
      final xMin = (det.bbox[1] * frame.width).toInt().clamp(0, frame.width - 1);
      final yMax = (det.bbox[2] * frame.height).toInt().clamp(0, frame.height - 1);
      final xMax = (det.bbox[3] * frame.width).toInt().clamp(0, frame.width - 1);

      // Choose colour
      img.ColorRgb8 boxColor;
      String label;
      if (det.isCar) {
        boxColor = _colorCar;
        label = 'Car';
      } else if (det.isFallen) {
        boxColor = _colorFallen;
        final id = det.objectId;
        label = id != null ? 'Bottle #$id ✓' : 'Fallen';
      } else {
        boxColor = _colorStanding;
        final id = det.objectId;
        label = id != null ? 'Bottle #$id' : 'Bottle';
      }

      // Draw bounding box (3px thick)
      for (int t = 0; t < 3; t++) {
        img.drawRect(frame,
            x1: xMin + t, y1: yMin + t,
            x2: xMax - t, y2: yMax - t,
            color: boxColor);
      }

      // Draw label background + text
      img.fillRect(frame,
          x1: xMin, y1: yMin - 18 < 0 ? 0 : yMin - 18,
          x2: xMin + label.length * 7 + 4, y2: yMin,
          color: boxColor);
      img.drawString(frame,
          label,
          font: img.arial14,
          x: xMin + 2,
          y: yMin - 16 < 0 ? 1 : yMin - 16,
          color: _colorLabel);
    }
  }

  Future<double> _getVideoFps(String videoPath) async {
    try {
      final session = await FFmpegKit.execute(
          '-i "$videoPath" -hide_banner 2>&1 | grep fps');
      final output = await session.getOutput() ?? '';
      final match = RegExp(r'(\d+(?:\.\d+)?)\s*fps').firstMatch(output);
      if (match != null) return double.parse(match.group(1)!);
    } catch (_) {}
    return 30.0; // default fallback
  }

  void _safeDelete(Directory dir) {
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    } catch (_) {}
  }
}

/// Result returned after the full annotation pipeline completes
class AnnotationResult {
  final String outputVideoPath;
  final ScoringResult scoringResult;
  final int totalFrames;

  const AnnotationResult({
    required this.outputVideoPath,
    required this.scoringResult,
    required this.totalFrames,
  });
}
