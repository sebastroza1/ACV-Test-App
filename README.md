# ACV Test App

Aplicación Flutter para screening FAST (Face, Arm, Speech).

## Modelo facial activo

El módulo Face usa únicamente:

- `artifacts/palsy_facemesh_mobile.tflite`
- `artifacts/feature_spec.json`

Pipeline móvil:

1. Captura de imagen.
2. FaceMesh (ML Kit) para landmarks.
3. Construcción de features geométricas.
4. Normalización con `mean/std` de `feature_spec.json`.
5. Inferencia TFLite.
6. Score vs threshold (`classifier_threshold_mobile` / fallback `classifier_threshold`).

## Assets requeridos en pubspec

```yaml
flutter:
  assets:
    - assets/i18n/
    - assets/config/
    - artifacts/
```

## Configuración

`assets/config/app_config.json` debe apuntar a:

- `modelAssetPath: artifacts/palsy_facemesh_mobile.tflite`
- `featureSpecAssetPath: artifacts/feature_spec.json`
