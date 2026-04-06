# Face Test Pipeline (Facial droop)

Pipeline implementado en móvil:

1. Captura de imagen desde cámara frontal.
2. Preprocesamiento ligero (crop + resize según `img_size`).
3. Detección de landmarks con ML Kit FaceMesh.
4. Construcción del vector geométrico.
5. Carga de `artifacts/feature_spec.json`.
6. Normalización con `mean` y `std`.
7. Inferencia con `artifacts/palsy_facemesh_mobile.tflite`.
8. Score de caída facial y decisión por threshold (`classifier_threshold_mobile` cuando existe).

Este módulo **no** realiza reconocimiento de identidad ni clasificación de emociones.
