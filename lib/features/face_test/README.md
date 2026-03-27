# Face Test Module

Módulo `face_test` implementado con Clean Architecture + BLoC + get_it.

## Flujo
1. Inicializa cámara frontal y preview en vivo.
2. Ejecuta detección de rostro genérica sobre frames de preview.
3. Valida si el rostro está dentro de la guía oval.
4. Captura automática de 10 imágenes por gesto (`neutral`, `smile`, `angry`).
5. Pipeline por imagen:
   - Preprocesamiento (crop/equalización tipo CLAHE).
   - Extracción de landmarks (vector de 1404).
   - Normalización por `feature_spec.json`.
   - Inferencia ONNX (`palsy_facemesh_mlp.onnx`).
6. Construye resultados individuales, promedio por serie y resultado global.

## Compatibilidad
- En emulador o entorno sin plugins nativos completos, usa mocks por `useMocks=true` en `assets/config/app_config.json`.
- El resultado `inconclusive` evita crasheos cuando no hay rostro o landmarks.

## Estructura
- `presentation/`: BLoC, estados/eventos y pantalla.
- `domain/`: entidades + use cases + repositorio abstracto.
- `data/`: data sources de cámara, detector preview, landmarks, modelo ONNX y repositorio impl.
