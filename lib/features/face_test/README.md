# Face Test Module

Módulo `face_test` implementado con Clean Architecture + BLoC + get_it.

## Pipeline real implementado (fiel al contrato `modelo_Mobila_Face`)
1. Detección de rostro (ML Kit) y selección de rostro más grande.
2. Recorte cuadrado con padding 0.40.
3. CLAHE-like por tiles sobre escala de grises.
4. Resize a `img_size` desde `feature_spec.json`.
5. FaceMesh 468 (XYZ completos).
6. Flatten a 1404 y normalización con `mean/std` del spec.
7. Inferencia real con TFLite float32.
8. Interpretación con `labels.txt` y `classifier_threshold` del spec.

## Flujo funcional
- 10 capturas válidas por gesto (`neutral`, `smile`, `angry`).
- Reintentos automáticos ante fallas de rostro/landmarks.
- Resultado por imagen, promedio por gesto y consolidado global.
- Severidad: sin indicios / leve / moderada / alta.

## Modelo móvil
La app espera `assets/models/palsy_facemesh_mlp_float32.tflite`.

Si aún no existe, exportar desde la raíz del repo con:

```bash
python modelo_Mobila_Face/export_mobile_model.py
```

Luego copiar el `.tflite` generado a `assets/models/`.
