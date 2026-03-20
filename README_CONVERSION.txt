Modelo convertido y preparado para integración móvil.

Contenido:
- palsy_facemesh_mlp.onnx          -> modelo convertido desde .keras a ONNX
- palsy_facemesh_mlp.keras         -> modelo original
- feature_spec.json                -> especificación de entrada y normalización
- labels.txt                       -> etiquetas de salida

Entrada esperada del modelo:
- Vector float32 de tamaño 1404
- Formato: 468 landmarks x (x,y,z)
- Orden: [x1,y1,z1,x2,y2,z2,...,x468,y468,z468]

Pipeline esperado:
1. Capturar frame frontal.
2. Detectar rostro.
3. Recortar rostro.
4. Aplicar CLAHE.
5. Extraer 468 landmarks faciales.
6. Aplanar a 1404 valores.
7. Estandarizar con mean/std de feature_spec.json.
8. Ejecutar inferencia.
9. Interpretar salida con threshold 0.5:
   - < 0.5 => normal
   - >= 0.5 => palsy

Notas:
- La conversión realizada aquí fue de .keras a .onnx.
- No se generó .tflite en este entorno.
- Para Flutter, puedes usar este modelo con ONNX Runtime Mobile o convertir posteriormente ONNX/.keras a TFLite en un entorno con TensorFlow.
