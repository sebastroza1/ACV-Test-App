# Módulo Face híbrido

El módulo Face realiza una única medición neutral y frontal. No solicita
gestos ni ejercicios faciales.

## Flujo

1. `CameraFaceDataSource` abre la cámara y convierte cada frame Android a
   NV21, incluyendo cámaras que entregan `YUV_420_888` en tres planos.
2. `FaceLandmarkerChannel` ejecuta MediaPipe Face Landmarker en Android y
   devuelve los landmarks normalizados.
3. `HybridFaceAnalyzer` valida óvalo y postura, normaliza los landmarks,
   calcula el score geométrico, genera las 237 características definidas por
   los schemas y ejecuta los modelos Stage 1 y Stage 2.
4. `HybridFaceService` exige 12 frames válidos consecutivos. Cualquier frame
   con postura inválida reinicia la medición.
5. El resultado se entrega como `HybridFaceResult` y se conserva dentro de
   `FaceAssessment` para continuar hacia Speech y el resultado FAST.

## Assets de runtime

- `models_mobile/face_landmarker.task`
- `models_mobile/stage1_asymmetry_best.tflite`
- `models_mobile/stage1_asymmetry_feature_schema.json`
- `models_mobile/stage2_central_best.tflite`
- `models_mobile/stage2_central_feature_schema.json`

Los archivos Keras no forman parte del runtime móvil.
