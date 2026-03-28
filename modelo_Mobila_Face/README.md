# modelo_Mobila_Face

Este paquete deja tu modelo listo para integrarlo en la app sin cambiar el comportamiento del entrenamiento.

## Objetivo
No empeorar el modelo. Por eso la recomendacion es exportarlo a **TFLite float32** desde el `.keras` original y mantener exactamente el mismo preprocesamiento.

## Archivos incluidos
- `palsy_facemesh_mlp.keras`: modelo original entrenado.
- `feature_spec.json`: media, desviacion estandar, input_dim, img_size y threshold.
- `labels.txt`: etiquetas del clasificador.
- `app_contract.json`: contrato tecnico para que Codex implemente el flujo correctamente.
- `export_mobile_model.py`: script para generar TFLite float32 y float16 en tu maquina.
- `reference_inference_pipeline.py`: referencia exacta del pipeline de inferencia.
- `codex_prompt.txt`: prompt listo para pegar en Codex.

## Lo mas importante
La precision se puede perder mas por cambiar el preprocesamiento que por la conversion a TFLite.

La app debe respetar este pipeline:
1. Detectar el rostro.
2. Escoger la cara mas grande.
3. Crop cuadrado con padding.
4. Aplicar CLAHE.
5. Redimensionar a 256 x 256.
6. Extraer 468 landmarks FaceMesh en XYZ.
7. Aplanar a vector de 1404 elementos.
8. Normalizar con `mean` y `std` del spec.
9. Ejecutar el modelo.
10. Comparar con `classifier_threshold`.

## Recomendacion de uso en la app
- Modelo recomendado: `palsy_facemesh_mlp_float32.tflite` una vez exportado.
- No recalibrar threshold dentro de la app.
- No cambiar landmarks, cantidad de puntos ni orden de features.
- No mezclar otro pipeline de crop para el clasificador.

## Flujo sugerido de interfaz
- Camara con ovalo para centrar rostro.
- Botones: tomar foto neutral, sonrisa y enojado.
- Capturar 10 frames validos por gesto.
- Mostrar probabilidad por frame.
- Mostrar promedio por gesto.
- Mostrar promedio global y sospecha de caida facial.
