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
   - camera capture abstraction
   - face crop + CLAHE placeholder pipeline hooks
   - landmark vector normalization with `feature_spec.json`
   - ONNX datasource abstraction plus mock fallback
4. Arm test with phone sensor + wearable abstraction:
   - symmetry
   - start delay
   - stability
   - timestamp alignment/windowing/interpolation processor
5. Final result with weighted score, category, and recommendation.

## Setup

1. Install Flutter SDK 3.3+.
2. Run `flutter pub get`.
3. Place the provided ONNX model at `assets/models/palsy_facemesh_mlp.onnx`.
4. If needed, replace the placeholder Android package name in `android/` to match your project.
5. Run on emulator or device:
   - `flutter run`

## Mock-Friendly Emulator Support

The default asset config enables mocks so the app can run on Android/iOS emulators without microphone, camera, or wearable hardware.

Config file: `assets/config/app_config.json`

```json
{
  "useMocks": true
}
```

Set `useMocks` to `false` when wiring the real plugins and model runtime.

## Permissions

The app requests and coordinates:
- microphone
- camera
- bluetooth

## Notes About ONNX

The repository includes:
- `assets/models/labels.txt`
- `assets/models/feature_spec.json`

The actual `palsy_facemesh_mlp.onnx` binary is expected to be provided separately. The `OnnxFacialDroopModelDataSource` is intentionally wrapped behind abstractions so it can later be replaced with TensorFlow Lite or a native bridge without impacting domain/presentation layers.

## Suggested Commands

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```
