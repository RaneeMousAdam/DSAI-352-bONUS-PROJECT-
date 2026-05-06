# Bottle Detection App — Fully Offline Setup Guide

## Overview

| Property | Details |
|----------|---------|
| **Framework** | Flutter |
| **Platform** | Android only |
| **ML Model** | Custom TFLite model (provided, no conversion needed) |
| **IDE** | VS Code |
| **Input** | Video uploaded from phone gallery |
| **Processing** | 100% on-device, no internet required |
| **Output** | Total score + hit order + annotated video with bounding boxes + car path overlay |

---

## What the App Does

1. User selects a video from the phone gallery (toy car hitting bottles)
2. App processes the video **entirely on the phone**
3. The TFLite model detects and **labels each bottle** with a unique ID (Bottle #1, #2, #3…)
4. The model classifies each detected object as one of:
   - 🍾 **Bottle (standing)** — upright, not yet hit
   - 🍾💥 **Bottle (fallen)** — knocked down, counts as a score
   - 🚗 **Car** — toy car on the ground
5. **Car path is drawn** across frames to visualize the route the car took
6. Shows final results:
   - ✅ **Total score** — how many bottles were knocked down
   - 🔢 **Hit order** — Bottle #1 hit first, Bottle #2 second, etc.
   - 🎥 **Annotated video** — bounding boxes + car path overlay, saved locally

---

## Requirements

### Hardware
- Android phone running **Android 7.0+** (API level 24 minimum)
- At least **3GB RAM** recommended for smooth video processing
- Enough storage for annotated output video

### Development Tools
- **VS Code** with the Flutter & Dart extensions installed
- Flutter SDK ≥ 3.10.0
- Android SDK (installed via Flutter, no Android Studio needed)
- A physical Android device or Android emulator via VS Code

---

## Setup Steps

### 1. Create Flutter Project

```bash
flutter create bottle_detection_app
cd bottle_detection_app
code .
```

---

### 2. Update `pubspec.yaml`

Replace the `dependencies` section with:

```yaml
dependencies:
  flutter:
    sdk: flutter
  video_player: ^2.7.0
  image_picker: ^1.0.4
  tflite_flutter: ^0.10.4
  path_provider: ^2.1.0
  ffmpeg_kit_flutter: ^6.0.3
  image: ^4.1.3

flutter:
  uses-material-design: true
  assets:
    - assets/models/bottle_car_detector.tflite
    - assets/models/labels.txt
```

Then run:

```bash
flutter pub get
```

---

### 3. Add the TFLite Model to the Project

Create the assets folder and place your provided model files inside:

```bash
mkdir -p assets/models
```

Copy your files into `assets/models/`:
```
assets/models/
├── bottle_car_detector.tflite    ← your provided TFLite model
└── labels.txt                    ← class labels file
```

**`labels.txt`** should contain the classes your model was trained on, one per line. Example:
```
bottle_standing
bottle_fallen
car
```

> The model is already trained to distinguish between a **standing bottle**, a **fallen bottle**, and the **car** — no extra logic needed to determine bottle status.

---

### 4. Configure Android Permissions

**`android/app/src/main/AndroidManifest.xml`:**

```xml
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" />
<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" />
<uses-permission android:name="android.permission.READ_MEDIA_VIDEO" />
```

**`android/app/build.gradle`:**

```gradle
android {
    compileSdk 34

    defaultConfig {
        minSdkVersion 24
        targetSdkVersion 34
    }

    aaptOptions {
        noCompress "tflite"    // Prevents Flutter from compressing the model file
    }
}
```

---

## How Detection & Scoring Works

### Step 1 — Frame Extraction
- Video is split into individual frames using `ffmpeg_kit_flutter`
- Frames are resized to match the TFLite model's expected input size

### Step 2 — Object Detection (per frame)
- Each frame is passed through the TFLite model
- The model returns bounding boxes and class labels for all detected objects:
  - `bottle_standing` → upright bottle, not yet hit
  - `bottle_fallen` → knocked-down bottle ✅ counts toward score
  - `car` → toy car position in this frame

### Step 3 — Bottle Scoring
- Each detected `bottle_fallen` is assigned a hit ID based on the order it first appears as fallen
- Hit order is determined by **which frame the bottle first appears as `bottle_fallen`**
- The **model itself determines the bottle's status** — no manual calculation needed

```
Score     = number of unique bottles classified as "bottle_fallen" across all frames
Hit Order = sorted by the frame number each bottle first appeared as fallen
```

### Step 4 — Car Path Visualization
- The bounding box center of the `car` detection is recorded in each frame
- All car center points are connected with a **colored line/trail** drawn on the video
- This path is overlaid on the annotated video to show the exact route the car traveled

### Step 5 — Annotated Video Output
- Bounding boxes drawn around every detected object in every frame
- Standing bottles labeled: **"Bottle #N"**
- Fallen bottles labeled: **"Bottle #N ✅"** with a different color
- Car labeled: **"Car 🚗"**
- Car path drawn as a continuous colored trail across all frames
- Output video saved to phone gallery

---

## App UI Flow

```
[ Home Screen ]
      │
      ▼
[ Pick Video from Gallery ]   ← uses image_picker
      │
      ▼
[ Processing Screen ]
  - Progress bar (frame X of Y)
  - "Detecting objects..." status
  - Runs in background (Dart Isolate — UI stays responsive)
      │
      ▼
[ Results Screen ]
  ┌──────────────────────────────────┐
  │  🏆 Score: 4 / 5 bottles hit    │
  │                                  │
  │  Hit Order:                      │
  │  1st → Bottle #3  (frame 42)    │
  │  2nd → Bottle #1  (frame 67)    │
  │  3rd → Bottle #5  (frame 89)    │
  │  4th → Bottle #2  (frame 104)   │
  │                                  │
  │  [ ▶ Play Annotated Video ]      │
  │  [ 💾 Save to Gallery ]          │
  └──────────────────────────────────┘
```

---

## File Structure

```
bottle_detection_app/
├── lib/
│   ├── main.dart                   # App entry point & navigation
│   ├── screens/
│   │   ├── home_screen.dart        # Video picker UI
│   │   ├── processing_screen.dart  # Progress & background processing
│   │   └── results_screen.dart     # Score, hit order, video playback
│   ├── services/
│   │   ├── detector.dart           # TFLite inference wrapper
│   │   ├── scorer.dart             # Score & hit order logic (based on model output)
│   │   ├── car_path.dart           # Records car positions & draws path overlay
│   │   └── video_annotator.dart    # Draw boxes, path & export video (ffmpeg)
│   └── models/
│       └── detection_result.dart   # Data model (label, bbox, confidence, frameIndex)
├── assets/
│   └── models/
│       ├── bottle_car_detector.tflite   # Your provided TFLite model
│       └── labels.txt                   # Class labels
├── android/
│   └── app/
│       ├── src/main/AndroidManifest.xml
│       └── build.gradle
└── pubspec.yaml
```

---

## Running the App in VS Code

### Connect your Android device
1. Enable **Developer Options** on your Android phone
2. Enable **USB Debugging**
3. Connect phone via USB
4. In VS Code terminal, verify device is detected:
```bash
flutter devices
```

### Run the app
```bash
flutter run
```

Or use the VS Code **Run & Debug** panel (F5) with the Flutter launch configuration.

### Hot reload during development
- Press **r** in the terminal for hot reload
- Press **R** for full restart

---

## Processing Time Estimates

| Video Length | Frames (30fps) | Estimated Time (mid-range phone) |
|-------------|---------------|----------------------------------|
| 10 seconds  | 300 frames    | ~1–2 minutes |
| 30 seconds  | 900 frames    | ~3–6 minutes |
| 60 seconds  | 1800 frames   | ~6–12 minutes |

> Processing runs in a background **Dart Isolate** so the UI stays responsive with a live progress bar.

---

## Troubleshooting

| Problem | Solution |
|---------|---------|
| "Model not found" error | Check `assets/models/` path in `pubspec.yaml`, then run `flutter pub get` |
| No objects detected | Ensure good lighting; check confidence threshold in `detector.dart` |
| `flutter devices` shows no device | Enable USB Debugging on phone; try a different USB cable |
| App crashes during processing | Process every 2nd or 3rd frame instead of every frame to reduce load |
| Annotated video not saving | Check `WRITE_EXTERNAL_STORAGE` permission is granted in device settings |
| Car path not drawing | Verify model is detecting the `car` class correctly in each frame |

---

## Tips for Best Results

- 🎥 **Lighting**: Record in good, even lighting — avoid shadows over bottles
- 📐 **Camera angle**: Top-down or slight angle works best for clear bottle visibility
- 🍾 **Bottle spacing**: Keep bottles separated so each gets its own bounding box
- ⏱️ **Video length**: Keep test videos under 30 seconds initially
- 🚗 **Car visibility**: Make sure the car is always visible in frame for a clean path trail

---

## Notes

- **Fully offline** — no internet needed after the app is built
- **All processing on-device** — no data sent anywhere
- **Video stays on phone** — annotated output saved to local gallery
- **No backend, no API, no server required**
- **Bottle status determined entirely by the TFLite model** — standing vs. fallen is a model output, not calculated by the app
- **Car path** is visualized as a continuous trail across all video frames in the annotated output
