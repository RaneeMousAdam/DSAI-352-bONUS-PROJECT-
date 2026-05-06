# Offline Mobile Object Detection for Bottle Scoring

This repository contains a fully offline, edge-AI Android mobile application built with the Flutter framework. The app processes videos of a toy car hitting standing bottles, identifies their dynamic states (standing vs. fallen), tracks hit order, and outputs an annotated video with a computed total score.

## Features

- **On-Device AI Inference:** Uses a custom TensorFlow Lite (TFLite) YOLOv8 object detection model with embedded Non-Maximum Suppression (NMS) to ensure 100% offline, privacy-preserving processing.
- **Centroid Distance Tracking:** Implements a robust center-point distance algorithm to track bottles as their bounding box shapes drastically change from standing (vertical) to fallen (horizontal), avoiding the severe limitations of standard Intersection-over-Union (IoU) algorithms.
- **Dynamic Annotated Video Generation:** Utilizes FFmpeg to decompose input videos into frames, overlay bounding boxes and car trajectory paths, and reassemble them into a final output MP4 saved directly to the device gallery.
- **Background Isolate Processing:** Keeps the application UI fully responsive while heavy tensor manipulations and frame extractions run in a background Dart isolate.

## Project Structure

- `/assets/models`: Contains the optimized `best_float32.tflite` model and `labels.txt` mapping.
- `/bottle_detection_app`: The main Flutter project root.
  - `/lib/models`: Data structures and schemas.
  - `/lib/screens`: Interactive Flutter UIs (Home, Processing, Results).
  - `/lib/services`: Core logic including TFLite tensor parsing (`detector.dart`), FFmpeg pipelines (`video_annotator.dart`), and tracking logic (`scorer.dart`).
- `report.tex`: Academic LaTeX report documenting the methodology and technical architecture.

## Installation and Build

### Prerequisites
- Flutter SDK (3.22.0 or newer)
- Android SDK 35 and NDK 27.0
- An Android physical device or emulator

### Build Steps
1. Clone this repository.
2. Navigate to the app directory: `cd bottle_detection_app`
3. Fetch dependencies: `flutter pub get`
4. Connect an Android device and run: `flutter run --release`

## Technical Details

- **Model Input:** 320x320x3 Normalized RGB Array.
- **Model Output:** `[1, 300, 6]` tensor corresponding to `[xmin, ymin, xmax, ymax, score, class_id]`.
- **Supported Classes:** Car, bottle (standing), fallen (knocked down).

## Author

Developed for the DSAI-352 Computer Vision Bonus Project by Raneem Mousa.
