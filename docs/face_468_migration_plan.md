# MVP de migración a modelo Face 468 (mobile-compatible)

## Objetivo
Migrar el sistema a un modelo y `feature_spec.json` compatibles con runtime real mobile (`468` landmarks), sin tocar UI ni lógica clínica.

## Estado actual
- Runtime mobile: `google_mlkit_face_mesh_detection`.
- El detector puede devolver `468` landmarks en producción.
- Un modelo/spec entrenado para `478` genera `face_pipeline_mismatch` estructural.

## Estrategia mínima viable

### 1) Versionado de modelo
Mantener dos líneas de artefactos:

- **Legacy 478**
  - `artifacts/palsy_facemesh_mobile_478.tflite`
  - `artifacts/feature_spec_478.json`
  - `expectedLandmarkCount=478`
  - `feature_dim=1001` (956 + 45)

- **Mobile-compatible 468**
  - `artifacts/palsy_facemesh_mobile_468.tflite`
  - `artifacts/feature_spec_468.json`
  - `expectedLandmarkCount=468`
  - `feature_dim=1001` (936 + 65)

### 2) Ruta de entrenamiento/exportación 468
Entrenar y exportar una nueva versión usando exactamente 468 landmarks reales:

1. extracción de landmarks con backend equivalente al runtime mobile (468);
2. builder de features 468 consistente con mobile (`landmarks_xy_468 + symmetry_65`);
3. recalcular `mean/std` con ese vector;
4. entrenar modelo;
5. exportar `.tflite`;
6. exportar `feature_spec_468.json` (incluye `feature_dim`, `img_size`, `mean`, `std`, `labels`, `classifier_threshold_mobile`).

### 3) Selección de spec/model en app
Controlado por `assets/config/app_config.json`:

- `modelAssetPath`
- `featureSpecAssetPath`
- `expectedLandmarkCount`
- `expectedVectorLength`

No requiere cambios de UI ni de flujo clínico.

### 4) Compatibilidad en builder (implementado)
El builder soporta ambos esquemas:

- 478 -> geometría training legacy 478 (956 + 45)
- 468 -> geometría mobile-compatible 468 (936 + 65)

Siempre valida longitud final contra `feature_spec` (`expectedVectorLength`).

### 5) Diagnóstico obligatorio en runtime
Mantener logs:

- `expected_landmark_count`
- `actual_landmark_count`
- `expected_vector_length`
- `actual_vector_length_before_validation`
- `mismatch_reason_exact`

## Cambio mínimo para “no romper app”
1. entrenar/exportar artefactos 468;
2. apuntar config a `*_468`;
3. desplegar sin tocar UI.

## Scripts incluidos para fase 468

- `train_export_face_468.py`
  - entrada: `dataset.npz` con `landmarks[N,468,3]` y `labels[N]`
  - salida:
    - `artifacts/palsy_facemesh_mobile_468.tflite`
    - `artifacts/feature_spec_468.json`
    - `artifacts/training_summary_468.json`
    - opcional: `artifacts/palsy_facemesh_mobile_468.keras`

- `validate_468_artifacts.py`
  - valida:
    - `expectedLandmarkCount=468`
    - consistencia `expectedVectorLength` vs `feature_dim`
    - inferencia TFLite exitosa vía `validate_mobile_pipeline.py`

## Riesgos
- métricas clínicas pueden variar entre 478 y 468; requiere validación de performance antes de reemplazo global.
- mantener fallback a 478 solo para entornos donde detector realmente entregue 478.
