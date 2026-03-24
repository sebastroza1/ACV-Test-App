# ACV-Test-App

ACV-Test-App is a Flutter mobile application that performs a sequential preventive stroke screening flow based on the FAST protocol: Speech → Face → Arm → Time.

## Architecture

- Clean Architecture + MVVM.
- `flutter_bloc` for presentation state.
- `get_it` for dependency injection.
- Result/Either pattern for failures.
- Fully localizable UI with JSON assets.
- Configurable thresholds and phrases from asset-based configuration.

## Folder Structure

```text
lib/
  core/
    di/
    errors/
    utils/
    i18n/
    presentation/
  features/
    speech_test/
    face_test/
    arm_test/
    result_test/
  app.dart
  main.dart
```

## Implemented Flow

1. Home screen with disclaimer, consent, and start action.
2. Speech test using a configurable phrase and metrics:
   - words per minute
   - pause count
   - phrase error rate
3. Face test with landmark-vector pipeline abstraction:
   - front-camera capture abstraction
   - face crop + CLAHE preprocessing hooks
   - 468-landmark vector expectation (1404 features)
   - dynamic normalization using `feature_spec.json`
   - ONNX datasource abstraction plus emulator-safe fallback
4. Arm test with phone sensor + wearable abstraction:
   - symmetry
   - start delay
   - stability
   - timestamp alignment/windowing/interpolation processor
5. Final result with weighted score, category, and recommendation.

## Model Files

The provided model files are now organized under `assets/models/`:

- `assets/models/palsy_facemesh_mlp.onnx`
- `assets/models/labels.txt`
- `assets/models/feature_spec.json`

The face module reads all three paths dynamically from `assets/config/app_config.json`, so the asset locations and thresholds are configurable without changing Dart code.

## Face Pipeline Notes

The current Dart-side pipeline already handles:

1. frame capture abstraction
2. preprocessing hook (crop + CLAHE placeholder)
3. landmark vector extraction abstraction
4. feature normalization in a background isolate
5. ONNX inference through `FacialDroopModelDataSource`
6. label mapping with configurable threshold
7. controlled fallback result when face detection or inference is unavailable

### Emulator / Mock behavior

- With `useMocks: true`, the app can run on Android/iOS emulators and still complete the FAST flow.
- With `useMocks: false`, the app switches to the ONNX datasource and attempts to use the `acv_test_app/onnx` platform channel first.
- If no native ONNX bridge is registered yet, the code falls back to a deterministic stub engine so the flow remains responsive instead of crashing.

## Setup

1. Install Flutter SDK 3.3+.
2. Run `flutter pub get`.
3. Confirm the model bundle exists at `assets/models/palsy_facemesh_mlp.onnx`.
4. Run the app:
   - `flutter run`

## Permissions

The app requests and coordinates:

- microphone
- camera
- bluetooth

## Recommended Next Native Step

To get true device-side ONNX inference instead of the deterministic fallback, register a native implementation for the `acv_test_app/onnx` method channel on Android/iOS and connect it to an ONNX runtime package or native bridge.

## Suggested Commands

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```


## Android v1 Embedding Migration (Fix for `deleted Android v1 embedding`)

If `flutter run` fails with `Build failed due to use of deleted Android v1 embedding`, verify:

- `MainActivity` extends `io.flutter.embedding.android.FlutterActivity` (v2 embedding).
- `android/app/src/main/AndroidManifest.xml` does **not** use `io.flutter.app.FlutterApplication`.
- The manifest contains:

```xml
<meta-data
    android:name="flutterEmbedding"
    android:value="2" />
```

This repository already uses the Android v2 embedding entrypoint and manifest metadata.
