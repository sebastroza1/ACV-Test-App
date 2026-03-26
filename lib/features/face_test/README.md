# Face Test Module

Módulo de captura y análisis facial para tamizaje FAST.

## Flujo implementado
1. Inicializa cámara frontal en vivo.
2. Detecta rostro genérico en preview (ML Kit) y valida posición dentro de guía ovalada.
3. Captura automática de 10 imágenes por gesto (`neutral`, `smile`, `angry`).
4. Por imagen ejecuta pipeline: preprocess -> extracción de landmarks -> inferencia ONNX.
5. Muestra resultados individuales por imagen, promedio por serie y consolidado global.

## Arquitectura
- `presentation`: Page + widgets + BLoC estados/eventos.
- `domain`: entidades de captura/análisis y use cases.
- `data`: datasources de cámara/detector/mesh/modelo + repository impl.

## Fallbacks
- Con `useMocks=true` en `assets/config/app_config.json` funciona en emulador sin hardware/modelo nativo.
