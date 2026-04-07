# Face Test Pipeline (Facial droop)

Este módulo evalúa **asimetría facial** (sospecha de caída facial) a partir de una ráfaga de imágenes por gesto.
No hace reconocimiento de identidad ni análisis de emociones.

## Flujo de alto nivel

1. **Inicialización de cámara frontal** y stream de preview.
2. **Validación en preview**: el rostro debe estar centrado, tamaño adecuado y estable.
3. **Captura por bloques** (neutral, sonrisa, enojo): intenta capturar `imageCount` frames válidos.
4. **Detección en still**:
   - detector de rostro para ubicar bounding box principal,
   - crop cuadrado con padding,
   - resize a `img_size` del `feature_spec`.
5. **Face Mesh** (468 puntos): extracción de landmarks 3D.
6. **Construcción de vector de features** (normalmente 1001).
7. **Normalización** con `mean` y `std` del `feature_spec`.
8. **Inferencia TFLite** con `palsy_facemesh_mobile.tflite`.
9. **Postproceso** por frame (score + label) y luego agregación por bloque y global.

## Parámetros que usa el pipeline

### 1) Configuración general (`assets/config/app_config.json`)

- `classifierThreshold`: umbral por defecto para clasificar score global/bloque como palsy.
- `minConfidence`: reservado para reglas de calidad (actualmente no bloquea inferencia por sí solo).
- `modelAssetPath`: ruta del modelo TFLite móvil.
- `featureSpecAssetPath`: ruta de `feature_spec.json` (dimensión, normalización, labels, threshold móvil).
- `expectedLandmarkCount`: cantidad esperada de landmarks FaceMesh (468).
- `expectedVectorLength`: longitud esperada del vector de entrada (1001 en esta versión).
- `runInBackgroundIsolate`: normalización en isolate (`compute`) para no bloquear UI.
- `maxImageFailuresPerBlock`: umbral de tolerancia a fallos por bloque (configurado, no forzado explícitamente en el loop actual).

### 2) Parámetros de captura por bloque (`FaceCaptureRequest`)

- `gestureType`: `neutral`, `smile` o `angry`.
- `imageCount`: cantidad objetivo de imágenes por bloque (default 10).
- `captureIntervalMs`: espera entre intentos (default 220 ms).
- `maxAttempts`: máximo de intentos para llegar a suficientes frames válidos (default 18).
- `minValidFrames`: mínimos válidos para considerar el bloque aceptable (default 8).

### 3) Parámetros de preview (gating antes de capturar)

- Guía central: 55% del ancho y 70% del alto del preview.
- Tamaño de rostro válido: ratio de área entre `0.14` y `0.62`.
- Inclinación (roll): se rechaza si `|headEulerAngleZ| > 20`.
- Estabilidad: ventana móvil de 5 cajas, requiere poca variación de centro/área.

### 4) Parámetros de preprocesamiento y landmarks

- `padRatio` del crop: `0.40`.
- Resize para mesh/model: `img_size` (viene del feature spec, fallback 256).
- Se acepta extracción solo si hay `expectedLandmarkCount` puntos.

### 5) Parámetros de features

- Si `expectedLength == 1001`:
  - `landmarks_xy`: 468 puntos × 2 = 936,
  - `symmetry_yz`: 32 pares × 2 = 64,
  - `mouth_angle`: 1,
  - total = 1001.
- Si `expectedLength == 1404`: modo legacy XYZ (468 × 3).

### 6) Parámetros de normalización e inferencia

- Normalización: `(x - mean[i]) / std[i]`.
- Validaciones:
  - NaN/Inf en vector normalizado => error.
  - Valores extremos (|x|>30) => sospecha fuerte de mismatch.
  - Valores críticos (|x|>100) => mismatch crítico.
  - En mismatch severo, se bloquea inferencia con `face_pipeline_mismatch`.
- Umbral principal del modelo:
  - prioriza `classifier_threshold_mobile` del feature spec,
  - fallback a `classifier_threshold`/`classifierThreshold` del spec,
  - último fallback `0.5`.

## Cómo decide el resultado

### Por imagen

- Sale `droopScore` en [0..1] (según output del modelo).
- Si `droopScore >= thresholdUsed` => `palsy`, si no `normal`.

### Por bloque (neutral/smile/angry)

- Promedia solo resultados concluyentes.
- `finalSeriesLabel` usa `config.classifierThreshold`.
- Severidad del bloque:
  - `>= 0.70` => high,
  - `>= 0.55` => moderate,
  - `>= classifierThreshold` => mild,
  - menor => none.

### Final global

- Promedio de scores/confidences de los 3 bloques válidos.
- Etiqueta final usando `config.classifierThreshold`.
- `mostCompromisedGesture`: bloque con mayor score promedio.

## Errores importantes para diagnóstico

- `face_camera_init_failed`: no se pudo abrir cámara.
- `face_capture_image_error`: fallo al tomar imagen.
- `face_no_face_detected`: no hubo rostro válido en la ráfaga.
- `face_preprocess_failed`: imagen inválida o no decodificable.
- `face_feature_spec_invalid`: spec inconsistente o ilegible.
- `face_invalid_input_dim` / `face_invalid_vector`: longitud de vector no coincide.
- `face_pipeline_mismatch`: features fuera de distribución esperada.
- `face_inference_failed`: error ejecutando TFLite.

## Qué revisar primero cuando “falla el pipeline”

1. Confirmar que `expectedVectorLength` y `feature_dim` del spec coinciden.
2. Verificar que `mean/std` tengan exactamente la misma longitud del vector.
3. Revisar si hay saturación o variación casi plana en scores.
4. Revisar logs de normalización (min/max/mean, NaN/Inf, out-of-range).
5. Validar que `img_size` del spec coincide con el flujo de crop+resize.
6. Validar que el threshold final usado es el esperado (`classifier_threshold_mobile` vs config).

## Cambio clave aplicado para equivalencia con entrenamiento

Se corrigió el builder para replicar **1:1** la estructura de `symmetry_features(...)`:

- `normalize_landmarks`: centra en `NOSE_TIP` y escala por `||FOREHEAD-CHIN|| + 1e-6`.
- `safe_ratio`: `a / (b + 1e-6)`.
- `safe_angle_deg`: `degrees(atan2(dy, dx))`.
- Vector final exacto:
  - `ptsn[:, :2].flatten()` = `956`,
  - `45` geométricas en el mismo orden del script,
  - total `1001`.

Antes de esta corrección, el bloque geométrico se estaba construyendo con una formulación de distancias no alineada con `symmetry_features(...)`.

## Validación empírica (imagen fija vs pipeline mobile)

Se agregó el script `validate_mobile_pipeline.py` para validar una imagen fija y emitir:

- `detected_landmark_count_first_pass`
- `detected_landmark_count_second_pass`
- `feature_vector_length`
- `raw_features_first_20`
- `normalized_features_first_20`
- `normalized_vector_min`
- `normalized_vector_max`
- `normalized_vector_mean_abs`
- `nan_count`
- `inf_count`
- `raw_tflite_output`
- `final_score`
- `threshold_used`
- `final_label`

Incluye además flags de diagnóstico para espejo/rotación/crop y hash de imagen de entrada.

### Validación cruzada real (training-compatible vs app móvil)

1. Genera baseline Python training-compatible sobre imagen fija:

```bash
python validate_mobile_pipeline.py \
  --image /ruta/imagen.jpg \
  --spec artifacts/feature_spec.json \
  --model artifacts/palsy_facemesh_mobile.tflite \
  > /tmp/training_debug.json
```

2. Ejecuta la app móvil en debug y captura un frame válido.
   Se exporta automáticamente:
   - `face_frame_debug_<frame_id>.json`
   - `face_frame_inference_<frame_id>.jpg`
   en `/storage/emulated/0/Download`.

3. Compara ambos caminos:

```bash
python cross_validate_face_pipeline.py \
  --training-json /tmp/training_debug.json \
  --mobile-json /storage/emulated/0/Download/face_frame_debug_<frame_id>.json
```

El comparador reporta:
- longitud de vector en ambos pipelines,
- diferencias medias absolutas (raw y normalized),
- diferencia de score final,
- etapa de divergencia estimada (`decode/preprocess/landmarks`, `feature_builder`, `normalization`, `tflite_parsing_or_input_distribution`).

## Diagnóstico de incompatibilidad detector-builder (Android)

Proveedor actual en app: `google_mlkit_face_mesh_detection` (`FaceMeshDetectorOptions.faceMesh`).

Si en runtime se observa `actual_landmark_count=468` con `expected_landmark_count=478`, el pipeline no puede construir el vector de entrenamiento (1001) de forma fiel y se reporta `face_pipeline_mismatch` con `mismatch_reason_exact`.

Cambio mínimo recomendado para eliminar el mismatch:

1. usar un proveedor de landmarks que entregue **478 reales** en mobile (equivalente a `refine_landmarks=True` del pipeline de entrenamiento), o
2. reentrenar/exportar un modelo compatible con 468 landmarks.

Sin alguno de esos cambios, forzar 478 sobre un runtime de 468 solo produce abortos por incompatibilidad estructural.

## Versiones de modelo soportadas

- **Legacy 478**: vector `1001 = 956 + 45` (entrenamiento legacy).
- **Mobile-compatible 468**: vector `1001 = 936 + 65` (alineado al runtime de 468 landmarks).

La selección se realiza por configuración (`modelAssetPath`, `featureSpecAssetPath`, `expectedLandmarkCount`, `expectedVectorLength`).

## Validación final de lock de captura (UI/BLoC)

Logs clave para verificar exclusión de captura:

- inicio: `[FACE_UI] start_block_capture gesture=...`
- solicitud ignorada por lock: `[FACE_UI] capture_request_ignored reason=capture_in_progress ...`
- finalización correcta: `[FACE_UI] capture_finished_success gesture=...`
- error + recuperación: `[FACE_UI] capture_error_recovered_to_camera_ready gesture=...`
- reactivación de botones: `[FACE_UI] capture_buttons_enabled`
- liberación de lock: `[FACE_UI] capture_lock_released`

Resultado esperado:

1. nunca dos capturas en paralelo;
2. botones deshabilitados durante captura y reactivados al finalizar;
3. tras error, UI vuelve a estado cámara lista;
4. con modelo/spec 468 correctamente conectados, no debe aparecer `face_pipeline_mismatch` estructural.
