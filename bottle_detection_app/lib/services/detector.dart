import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import '../models/detection_result.dart';

/// Wraps the TFLite model and performs per-frame object detection.
///
/// Model: best_float32.tflite
/// Input:  [1, 320, 320, 3]  float32 (normalized 0–1)
/// Output: depends on model type — we support SSD-style:
///   boxes   [1, N, 4]   float32  (yMin, xMin, yMax, xMax) normalized
///   classes [1, N]      float32  (class index)
///   scores  [1, N]      float32  (confidence)
///   count   [1]         float32  (number of detections)
class Detector {
  static const int _inputSize = 320;
  static const double _confidenceThreshold = 0.45;

  late Interpreter _interpreter;
  late List<String> _labels;
  bool _isInitialized = false;

  /// Call once before any detection. Safe to call multiple times.
  Future<void> initialize() async {
    if (_isInitialized) return;

    // Load interpreter
    _interpreter = await Interpreter.fromAsset(
      'assets/models/best_float32.tflite',
      options: InterpreterOptions()..threads = 4,
    );

    // Load labels
    final raw = await rootBundle.loadString('assets/models/labels.txt');
    _labels = raw
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    _isInitialized = true;
  }

  /// Run detection on a single decoded [img.Image] frame.
  /// Returns a list of [DetectionResult] above the confidence threshold.
  Future<List<DetectionResult>> detectFrame(
      img.Image frame, int frameIndex) async {
    if (!_isInitialized) await initialize();

    // Resize to 320×320
    final resized = img.copyResize(frame,
        width: _inputSize,
        height: _inputSize,
        interpolation: img.Interpolation.linear);

    // Build input tensor [1, 320, 320, 3] float32 normalized 0–1
    final inputBuffer = Float32List(_inputSize * _inputSize * 3);
    int idx = 0;
    for (int y = 0; y < _inputSize; y++) {
      for (int x = 0; x < _inputSize; x++) {
        final pixel = resized.getPixel(x, y);
        inputBuffer[idx++] = pixel.r / 255.0;
        inputBuffer[idx++] = pixel.g / 255.0;
        inputBuffer[idx++] = pixel.b / 255.0;
      }
    }

    final inputTensor = inputBuffer.reshape([1, _inputSize, _inputSize, 3]);

    // Prepare output tensors (SSD MobileNet / YOLO-style outputs)
    // We try to detect output shape dynamically
    final outputShapes = _interpreter.getOutputTensors();
    final results = <DetectionResult>[];

    // Allocate output buffers based on tensor shapes
    final outputs = <int, Object>{};
    for (int i = 0; i < outputShapes.length; i++) {
      final shape = outputShapes[i].shape;
      outputs[i] = _allocateBuffer(shape);
    }

    _interpreter.runForMultipleInputs([inputTensor], outputs);

    // Parse outputs — handle both SSD (4 outputs) and YOLO-style (1 output)
    if (outputShapes.length >= 4) {
      results.addAll(_parseSSDOutputs(outputs, frameIndex));
    } else if (outputShapes.length == 1) {
      results.addAll(_parseYOLOOutput(outputs[0]!, outputShapes[0].shape, frameIndex));
    }

    return results;
  }

  /// Parse standard SSD-style outputs: boxes, classes, scores, count
  List<DetectionResult> _parseSSDOutputs(
      Map<int, Object> outputs, int frameIndex) {
    final results = <DetectionResult>[];
    try {
      final boxes = (outputs[0]! as List).first as List; // [N, 4]
      final classes = (outputs[1]! as List).first as List; // [N]
      final scores = (outputs[2]! as List).first as List; // [N]
      final count = ((outputs[3]! as List).first as List).first as double;

      final n = count.toInt();
      for (int i = 0; i < n; i++) {
        final score = (scores[i] as double);
        if (score < _confidenceThreshold) continue;

        final classIdx = (classes[i] as double).toInt();
        if (classIdx >= _labels.length) continue;

        final box = boxes[i] as List;
        results.add(DetectionResult(
          label: _labels[classIdx],
          confidence: score,
          bbox: [
            (box[0] as double).clamp(0.0, 1.0),
            (box[1] as double).clamp(0.0, 1.0),
            (box[2] as double).clamp(0.0, 1.0),
            (box[3] as double).clamp(0.0, 1.0),
          ],
          frameIndex: frameIndex,
        ));
      }
    } catch (e) {
      // silently ignore parse errors on individual frames
    }
    return results;
  }

  /// Parse TFLite NMS output tensor [1, N, 6]
  /// Format usually [xmin, ymin, xmax, ymax, score, class_id]
  List<DetectionResult> _parseYOLOOutput(
      Object output, List<int> shape, int frameIndex) {
    final results = <DetectionResult>[];
    try {
      final data = (output as List).first as List; // [N, 6]
      for (final row in data) {
        final r = row as List;
        if (r.length < 6) continue;

        // Auto-normalize if values are absolute (0-320)
        double normalize(double val) {
          if (val > 2.0) return val / _inputSize;
          return val;
        }

        final xMin = normalize(r[0] as double);
        final yMin = normalize(r[1] as double);
        final xMax = normalize(r[2] as double);
        final yMax = normalize(r[3] as double);
        final score = r[4] as double;
        final classIdx = (r[5] as double).toInt();

        if (score < _confidenceThreshold) continue;
        if (classIdx < 0 || classIdx >= _labels.length) continue;

        results.add(DetectionResult(
          label: _labels[classIdx],
          confidence: score,
          bbox: [
            yMin.clamp(0.0, 1.0),
            xMin.clamp(0.0, 1.0),
            yMax.clamp(0.0, 1.0),
            xMax.clamp(0.0, 1.0),
          ],
          frameIndex: frameIndex,
        ));
      }
    } catch (e) {
      // silently ignore
    }
    return results;
  }

  /// Allocate a nested List structure matching the given shape
  Object _allocateBuffer(List<int> shape) {
    if (shape.length == 1) return List.filled(shape[0], 0.0);
    if (shape.length == 2) {
      return List.generate(shape[0], (_) => List.filled(shape[1], 0.0));
    }
    if (shape.length == 3) {
      return List.generate(
          shape[0],
          (_) =>
              List.generate(shape[1], (_) => List.filled(shape[2], 0.0)));
    }
    return List.filled(shape.reduce((a, b) => a * b), 0.0);
  }

  void dispose() {
    if (_isInitialized) {
      _interpreter.close();
      _isInitialized = false;
    }
  }
}
