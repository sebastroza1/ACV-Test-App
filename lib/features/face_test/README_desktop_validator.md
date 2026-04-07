# Face Desktop Validator (Flutter)

Artefacto desktop para validar pipeline facial con webcam reutilizando el módulo Face existente.

## Reutilización del pipeline
Esta pantalla usa las mismas capas del módulo Face:
- `FaceFeatureBuilder` (mismo builder de features)
- `feature_spec.json` (misma carga/parsing)
- `palsy_facemesh_mobile.tflite` (misma inferencia)
- validaciones de mismatch (`face_pipeline_mismatch`)
- extracción/normalización de pipeline (`FaceLandmarkDataSource` + `FacialDroopModelDataSource`)

## Cómo abrir en app
1. Ejecuta la app Flutter (Android/iOS/Desktop).
2. En Home, pulsa **"Abrir validador Face"**.

## Windows desktop
1. Habilita soporte desktop (una vez):
```bash
flutter config --enable-windows-desktop
```
2. Verifica toolchain:
```bash
flutter doctor -v
```
3. Corre en Windows:
```bash
flutter pub get
flutter run -d windows
```

## Funcionalidad
- Preview de webcam.
- Estado de rostro detectado/centrado/estable.
- Botones:
  - Analizar frame único
  - Analizar ráfaga (5)
  - Analizar ráfaga (10)
  - Exportar debug
- Métricas mostradas en JSON (incluye score, label, longitudes, min/max/NaN/Inf y mismatch_reason_exact).
- Si no hay frames válidos (`ok_count=0`), el resultado de serie se marca como `final_label: inconclusive`.
- Exporta:
  - `desktop_debug_outputs/debug_face_image.jpg`
  - `desktop_debug_outputs/debug_features.json`
  - `desktop_debug_outputs/burst_results.json`

## Nota importante de provider en desktop
El provider actual de landmarks es `google_mlkit_face_mesh_detection` (alineado al mobile). En desktop (especialmente Windows) puede no existir implementación nativa del plugin y lanzar `MissingPluginException`; en ese caso se reporta en `mismatch_reason_exact`.

## Troubleshooting cámara en Windows
Si ves `MissingPluginException(No implementation found for method availableCameras...)`:
1. Verifica que tengas `camera_windows` en dependencias y ejecuta `flutter pub get`.
2. Cierra la app y vuelve a correr `flutter clean && flutter run -d windows`.
3. Si la cámara no inicia, la pantalla bloquea los botones de análisis y mostrará el error en UI para evitar resultados inválidos.
4. En algunos drivers de Windows, `startImageStream` no está soportado; el preview sigue funcionando para captura still, pero el estado detectado/centrado/estable de preview puede no actualizarse.
5. Si aparece `MissingPluginException` de `google_mlkit_face_detector`, ese plugin no tiene implementación desktop en tu entorno (limitación de proveedor de landmarks en Windows).
