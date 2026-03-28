import argparse
from pathlib import Path
import tensorflow as tf


def export_float32(model, out_path: Path):
    converter = tf.lite.TFLiteConverter.from_keras_model(model)
    tflite_model = converter.convert()
    out_path.write_bytes(tflite_model)


def export_float16(model, out_path: Path):
    converter = tf.lite.TFLiteConverter.from_keras_model(model)
    converter.optimizations = [tf.lite.Optimize.DEFAULT]
    converter.target_spec.supported_types = [tf.float16]
    tflite_model = converter.convert()
    out_path.write_bytes(tflite_model)


def main():
    parser = argparse.ArgumentParser(description="Genera artefactos moviles desde el modelo Keras sin cambiar el pipeline.")
    parser.add_argument("--model", default="palsy_facemesh_mlp.keras")
    parser.add_argument("--out", default=".")
    args = parser.parse_args()

    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    model = tf.keras.models.load_model(args.model, compile=False)

    export_float32(model, out_dir / "palsy_facemesh_mlp_float32.tflite")
    export_float16(model, out_dir / "palsy_facemesh_mlp_float16.tflite")

    print("OK - Exportados:")
    print(out_dir / "palsy_facemesh_mlp_float32.tflite")
    print(out_dir / "palsy_facemesh_mlp_float16.tflite")


if __name__ == "__main__":
    main()
