#!/usr/bin/env python3
"""Diagnóstico cruzado Flutter vs Python para pipeline Face."""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np

try:
    import cv2
    import mediapipe as mp
except Exception:
    cv2 = None
    mp = None


def _load_tflite_interpreter(model_path: str):
    try:
        import tflite_runtime.interpreter as tflite

        return tflite.Interpreter(model_path=model_path)
    except Exception:
        import tensorflow as tf  # type: ignore

        return tf.lite.Interpreter(model_path=model_path)


SYMMETRY_PAIRS = [
    (33, 263), (133, 362), (159, 386), (145, 374), (70, 300), (63, 293),
    (105, 334), (66, 296), (55, 285), (46, 276), (50, 280), (52, 282),
    (61, 291), (40, 270), (39, 269), (37, 267), (0, 17), (13, 14),
    (78, 308), (95, 324), (88, 318), (178, 402), (87, 317), (84, 314),
    (181, 405), (146, 375), (91, 321), (181, 405), (172, 397), (136, 365),
    (150, 379), (149, 378),
]


def _normalize_landmarks(points_xyz: np.ndarray) -> np.ndarray:
    norm = points_xyz.copy().astype(np.float32)
    norm[:, 0] = norm[:, 0] - 0.5
    norm[:, 1] = norm[:, 1] - 0.5
    return norm


def build_feature_blocks(points_xyz: np.ndarray, expected_length: int) -> Tuple[Dict[str, np.ndarray], np.ndarray]:
    if points_xyz.shape != (468, 3):
        raise ValueError(f"Landmarks inválidos: {points_xyz.shape}, esperado (468,3)")

    normalized = _normalize_landmarks(points_xyz)

    if expected_length == 1404:
        vec = normalized.flatten().astype(np.float32)
        return {'legacy_xyz': vec}, vec

    if expected_length != 1001:
        raise ValueError(f"Longitud no soportada: {expected_length}")

    xy = np.empty((468 * 2,), dtype=np.float32)
    xy[0::2] = normalized[:, 0]
    xy[1::2] = normalized[:, 1]

    asym: List[float] = []
    for left, right in SYMMETRY_PAIRS:
        l = normalized[left]
        r = normalized[right]
        asym.append(float(l[1] - r[1]))
        asym.append(float(l[2] - r[2]))

    mouth_left = normalized[61]
    mouth_right = normalized[291]
    mouth = np.array([float(math.atan2(mouth_right[1] - mouth_left[1], mouth_right[0] - mouth_left[0]))], dtype=np.float32)

    blocks = {
        'landmarks_xy': xy.astype(np.float32),
        'symmetry_yz': np.array(asym, dtype=np.float32),
        'mouth_angle': mouth,
    }
    vector = np.concatenate([blocks['landmarks_xy'], blocks['symmetry_yz'], blocks['mouth_angle']]).astype(np.float32)
    if vector.shape[0] != expected_length:
        raise ValueError(f"Feature length inválida: {vector.shape[0]} != {expected_length}")
    return blocks, vector


def extract_landmarks_with_mediapipe(image_path: Path, img_size: int) -> np.ndarray:
    if cv2 is None or mp is None:
        raise RuntimeError("Faltan dependencias: install opencv-python + mediapipe")

    bgr = cv2.imread(str(image_path))
    if bgr is None:
        raise RuntimeError(f"No se pudo leer imagen: {image_path}")

    rgb = cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB)
    rgb = cv2.resize(rgb, (img_size, img_size), interpolation=cv2.INTER_AREA)

    with mp.solutions.face_mesh.FaceMesh(
        static_image_mode=True,
        max_num_faces=1,
        refine_landmarks=False,
        min_detection_confidence=0.05,
        min_tracking_confidence=0.05,
    ) as fm:
        result = fm.process(rgb)

    if not result.multi_face_landmarks:
        raise RuntimeError("No se detectó FaceMesh en la imagen")

    lm = result.multi_face_landmarks[0].landmark
    if len(lm) != 468:
        raise RuntimeError(f"Landmark count inválido: {len(lm)}")

    return np.array([[p.x, p.y, p.z] for p in lm], dtype=np.float32)


def normalize(features: np.ndarray, mean: np.ndarray, std: np.ndarray) -> np.ndarray:
    if np.any(std == 0):
        raise RuntimeError("Std contiene cero; normalización inválida")
    return (features - mean) / std


def compare_vectors(a: np.ndarray, b: np.ndarray):
    diff = np.abs(a - b)
    mean_abs = float(diff.mean())
    max_abs = float(diff.max())
    corr = float(np.corrcoef(a, b)[0, 1]) if a.std() > 0 and b.std() > 0 else 0.0
    return mean_abs, max_abs, corr


def run_tflite(interpreter, vector: np.ndarray) -> np.ndarray:
    interpreter.allocate_tensors()
    input_details = interpreter.get_input_details()[0]
    output_details = interpreter.get_output_details()[0]
    interpreter.set_tensor(input_details['index'], vector[np.newaxis, :].astype(np.float32))
    interpreter.invoke()
    return np.array(interpreter.get_tensor(output_details['index']), dtype=np.float32).reshape(-1)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--debug-json', required=True)
    parser.add_argument('--image', required=True)
    parser.add_argument('--spec', default='artifacts/feature_spec.json')
    parser.add_argument('--model', default='artifacts/palsy_facemesh_mobile.tflite')
    parser.add_argument('--training-summary', default='artifacts/training_summary.json')
    args = parser.parse_args()

    flutter = json.loads(Path(args.debug_json).read_text(encoding='utf-8'))
    spec = json.loads(Path(args.spec).read_text(encoding='utf-8'))
    summary = None
    summary_path = Path(args.training_summary)
    if summary_path.exists():
        summary = json.loads(summary_path.read_text(encoding='utf-8'))

    feature_dim = int(spec['feature_dim'])
    mean = np.array(spec['mean'], dtype=np.float32)
    std = np.array(spec['std'], dtype=np.float32)
    img_size = int(spec.get('img_size', 256))
    threshold = float(spec.get('classifier_threshold_mobile', spec.get('classifier_threshold', 0.5)))

    if summary is not None:
        print('[FACE_COMPARE] training_input_dim=', int(summary.get('input_dim', -1)))
        print('[FACE_COMPARE] training_threshold_mobile=', float(summary.get('threshold_mobile', threshold)))
        mobile_metrics = summary.get('mobile_metrics', {})
        if mobile_metrics:
            print('[FACE_COMPARE] training_mobile_metrics=', mobile_metrics)

    flutter_raw = np.array(flutter['features_raw'], dtype=np.float32)
    flutter_norm = np.array(flutter['features_normalized'], dtype=np.float32)
    flutter_blocks = {k: np.array(v, dtype=np.float32) for k, v in flutter.get('feature_blocks', {}).items()}

    points = extract_landmarks_with_mediapipe(Path(args.image), img_size)
    py_blocks, python_raw = build_feature_blocks(points, feature_dim)
    python_norm = normalize(python_raw, mean, std)

    diff_mean_raw, diff_max_raw, corr_raw = compare_vectors(python_raw, flutter_raw)
    diff_mean_norm, diff_max_norm, corr_norm = compare_vectors(python_norm, flutter_norm)
    print('[FACE_COMPARE] vector_length python=', int(python_raw.shape[0]), 'flutter=', int(flutter_raw.shape[0]))
    print('[FACE_COMPARE] python_first5_raw=', python_raw[:5].tolist())
    print('[FACE_COMPARE] flutter_first5_raw=', flutter_raw[:5].tolist())
    print('[FACE_COMPARE] python_vs_flutter_diff_mean_raw=', diff_mean_raw)
    print('[FACE_COMPARE] python_vs_flutter_diff_max_raw=', diff_max_raw)
    print('[FACE_COMPARE] python_vs_flutter_corr_raw=', corr_raw)
    print('[FACE_COMPARE] python_vs_flutter_diff_mean=', diff_mean_norm)
    print('[FACE_COMPARE] python_vs_flutter_diff_max=', diff_max_norm)
    print('[FACE_COMPARE] python_vs_flutter_corr=', corr_norm)

    mismatch_block = None
    for name, py_block in py_blocks.items():
        fl_block = flutter_blocks.get(name)
        if fl_block is None:
            print(f'[FACE_COMPARE] python_vs_flutter_block_diff block={name} status=missing_in_flutter')
            mismatch_block = mismatch_block or name
            continue
        b_mean, b_max, b_corr = compare_vectors(py_block, fl_block)
        print(f'[FACE_COMPARE] python_vs_flutter_block_diff block={name} diff_mean={b_mean} diff_max={b_max} corr={b_corr}')
        if mismatch_block is None and b_max > 1e-3:
            mismatch_block = name

    intr = _load_tflite_interpreter(args.model)
    out_py = run_tflite(intr, python_norm)
    out_fl = run_tflite(intr, flutter_norm)

    print('[FACE_MODEL] output_python_features=', out_py.tolist())
    print('[FACE_MODEL] output_flutter_features=', out_fl.tolist())

    if mismatch_block is not None or diff_max_norm > 1e-3:
        print(f'CONCLUSION=PIPELINE_MISMATCH first_block={mismatch_block}')
    elif np.allclose(out_py, np.ones_like(out_py), atol=1e-3) and np.allclose(out_fl, np.ones_like(out_fl), atol=1e-3):
        print('CONCLUSION=MODEL_EXPORT_MISMATCH')
    else:
        print('CONCLUSION=MATCH_OK')


if __name__ == '__main__':
    main()
