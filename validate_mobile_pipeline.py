#!/usr/bin/env python3
"""Validación empírica del pipeline mobile de Face sobre imagen fija."""

from __future__ import annotations

import argparse
import hashlib
import json
import math
from dataclasses import dataclass
from pathlib import Path
from typing import Any

import numpy as np

try:
    import cv2
    import mediapipe as mp
except Exception as exc:  # pragma: no cover
    raise SystemExit(f"Missing dependencies (opencv-python, mediapipe): {exc}")


def load_tflite_interpreter(model_path: str):
    try:
        import tflite_runtime.interpreter as tflite

        return tflite.Interpreter(model_path=model_path)
    except Exception:
        import tensorflow as tf  # type: ignore

        return tf.lite.Interpreter(model_path=model_path)


# Índices exactos del script de entrenamiento
LEFT_EYE_OUTER = 33
LEFT_EYE_INNER = 133
RIGHT_EYE_INNER = 362
RIGHT_EYE_OUTER = 263
LEFT_MOUTH = 61
RIGHT_MOUTH = 291
UPPER_LIP = 13
LOWER_LIP = 14
NOSE_TIP = 1
CHIN = 152
FOREHEAD = 10
LEFT_BROW_OUTER = 70
RIGHT_BROW_OUTER = 300
LEFT_CHEEK = 234
RIGHT_CHEEK = 454
LEFT_EYE_TOP = 159
LEFT_EYE_BOTTOM = 145
RIGHT_EYE_TOP = 386
RIGHT_EYE_BOTTOM = 374
LEFT_BROW_MID = 105
RIGHT_BROW_MID = 334
LEFT_MOUTH_UP = 40
LEFT_MOUTH_DOWN = 91
RIGHT_MOUTH_UP = 270
RIGHT_MOUTH_DOWN = 321
NOSE_LEFT = 98
NOSE_RIGHT = 327
JAW_LEFT = 172
JAW_RIGHT = 397
SYMMETRY_PAIRS_468 = [
    (33, 263), (133, 362), (159, 386), (145, 374), (70, 300), (63, 293),
    (105, 334), (66, 296), (55, 285), (46, 276), (50, 280), (52, 282),
    (61, 291), (40, 270), (39, 269), (37, 267), (0, 17), (13, 14),
    (78, 308), (95, 324), (88, 318), (178, 402), (87, 317), (84, 314),
    (181, 405), (146, 375), (91, 321), (181, 405), (172, 397), (136, 365),
    (150, 379), (149, 378),
]


@dataclass
class PassResult:
    count: int
    pts: np.ndarray | None


def apply_clahe_like(bgr: np.ndarray) -> np.ndarray:
    lab = cv2.cvtColor(bgr, cv2.COLOR_BGR2LAB)
    l, a, b = cv2.split(lab)
    clahe = cv2.createCLAHE(clipLimit=2.0, tileGridSize=(8, 8))
    cl = clahe.apply(l)
    merged = cv2.merge((cl, a, b))
    return cv2.cvtColor(merged, cv2.COLOR_LAB2BGR)


def _mesh_points_px(rgb: np.ndarray, refine_landmarks: bool = True) -> PassResult:
    with mp.solutions.face_mesh.FaceMesh(
        static_image_mode=True,
        max_num_faces=1,
        refine_landmarks=refine_landmarks,
        min_detection_confidence=0.05,
        min_tracking_confidence=0.05,
    ) as fm:
        result = fm.process(rgb)

    if not result.multi_face_landmarks:
        return PassResult(count=0, pts=None)

    lm = result.multi_face_landmarks[0].landmark
    h, w = rgb.shape[:2]
    pts = np.array([[p.x * w, p.y * h, p.z * w] for p in lm], dtype=np.float32)
    return PassResult(count=len(lm), pts=pts)


def bbox_from_landmarks_with_margin(pts: np.ndarray, width: int, height: int, margin_ratio: float = 0.20) -> tuple[int, int, int, int, bool]:
    min_x = float(np.min(pts[:, 0]))
    max_x = float(np.max(pts[:, 0]))
    min_y = float(np.min(pts[:, 1]))
    max_y = float(np.max(pts[:, 1]))
    bw = max_x - min_x
    bh = max_y - min_y
    mx = bw * margin_ratio
    my = bh * margin_ratio

    x1f, y1f = min_x - mx, min_y - my
    x2f, y2f = max_x + mx, max_y + my

    x1 = max(0, int(math.floor(x1f)))
    y1 = max(0, int(math.floor(y1f)))
    x2 = min(width, int(math.ceil(x2f)))
    y2 = min(height, int(math.ceil(y2f)))

    crop_outside = x1f < 0 or y1f < 0 or x2f > width or y2f > height
    return x1, y1, x2, y2, crop_outside


def normalize_landmarks(pts: np.ndarray) -> np.ndarray:
    pts = pts.copy()
    center = pts[NOSE_TIP]
    pts = pts - center
    scale = np.linalg.norm(pts[FOREHEAD] - pts[CHIN]) + 1e-6
    pts = pts / scale
    return pts


def safe_ratio(a: float, b: float) -> float:
    return float(a / (b + 1e-6))


def safe_angle_deg(p1: np.ndarray, p2: np.ndarray) -> float:
    dx = p2[0] - p1[0]
    dy = p2[1] - p1[1]
    return float(np.degrees(np.arctan2(dy, dx)))


def symmetry_feature_blocks(pts: np.ndarray) -> dict[str, np.ndarray]:
    ptsn = normalize_landmarks(pts)

    def dist(a: int, b: int) -> float:
        return float(np.linalg.norm(ptsn[a, :2] - ptsn[b, :2]))

    def x(i: int) -> float:
        return float(ptsn[i, 0])

    def y(i: int) -> float:
        return float(ptsn[i, 1])

    xy_flatten: list[float] = ptsn[:, :2].flatten().tolist()

    interocular = dist(LEFT_EYE_OUTER, RIGHT_EYE_OUTER)
    mouth_width = dist(LEFT_MOUTH, RIGHT_MOUTH)
    face_height = dist(FOREHEAD, CHIN)
    brow_width = dist(LEFT_BROW_OUTER, RIGHT_BROW_OUTER)
    cheek_width = dist(LEFT_CHEEK, RIGHT_CHEEK)
    jaw_width = dist(JAW_LEFT, JAW_RIGHT)
    nose_width = dist(NOSE_LEFT, NOSE_RIGHT)

    base_measures = [interocular, mouth_width, face_height, brow_width, cheek_width, jaw_width, nose_width]

    vertical_asymmetry = [
        abs(y(LEFT_MOUTH) - y(RIGHT_MOUTH)),
        abs(y(LEFT_EYE_OUTER) - y(RIGHT_EYE_OUTER)),
        abs(y(LEFT_EYE_INNER) - y(RIGHT_EYE_INNER)),
        abs(y(LEFT_BROW_OUTER) - y(RIGHT_BROW_OUTER)),
        abs(y(LEFT_BROW_MID) - y(RIGHT_BROW_MID)),
        abs(y(LEFT_CHEEK) - y(RIGHT_CHEEK)),
    ]

    horizontal_asymmetry = [
        abs(abs(x(LEFT_MOUTH)) - abs(x(RIGHT_MOUTH))),
        abs(abs(x(LEFT_EYE_OUTER)) - abs(x(RIGHT_EYE_OUTER))),
        abs(abs(x(LEFT_BROW_OUTER)) - abs(x(RIGHT_BROW_OUTER))),
        abs(abs(x(LEFT_CHEEK)) - abs(x(RIGHT_CHEEK))),
        abs(abs(x(JAW_LEFT)) - abs(x(JAW_RIGHT))),
    ]

    left_eye_width = dist(LEFT_EYE_OUTER, LEFT_EYE_INNER)
    right_eye_width = dist(RIGHT_EYE_OUTER, RIGHT_EYE_INNER)
    left_eye_open = dist(LEFT_EYE_TOP, LEFT_EYE_BOTTOM)
    right_eye_open = dist(RIGHT_EYE_TOP, RIGHT_EYE_BOTTOM)

    eye_left_right = [
        left_eye_width,
        right_eye_width,
        abs(left_eye_width - right_eye_width),
        left_eye_open,
        right_eye_open,
        abs(left_eye_open - right_eye_open),
        safe_ratio(left_eye_open, left_eye_width),
        safe_ratio(right_eye_open, right_eye_width),
        abs(safe_ratio(left_eye_open, left_eye_width) - safe_ratio(right_eye_open, right_eye_width)),
    ]

    left_mouth_open = dist(LEFT_MOUTH_UP, LEFT_MOUTH_DOWN)
    right_mouth_open = dist(RIGHT_MOUTH_UP, RIGHT_MOUTH_DOWN)
    mouth_line_angle = safe_angle_deg(ptsn[LEFT_MOUTH, :2], ptsn[RIGHT_MOUTH, :2])

    mouth_commissures = [
        left_mouth_open,
        right_mouth_open,
        abs(left_mouth_open - right_mouth_open),
        mouth_line_angle,
        float(y(UPPER_LIP)),
        float(y(LOWER_LIP)),
        abs(y(UPPER_LIP) - y(LOWER_LIP)),
    ]

    left_mouth_to_nose = dist(LEFT_MOUTH, NOSE_TIP)
    right_mouth_to_nose = dist(RIGHT_MOUTH, NOSE_TIP)
    nose_mouth = [
        left_mouth_to_nose,
        right_mouth_to_nose,
        abs(left_mouth_to_nose - right_mouth_to_nose),
        safe_ratio(left_mouth_to_nose, mouth_width),
        safe_ratio(right_mouth_to_nose, mouth_width),
    ]

    left_brow_eye = dist(LEFT_BROW_MID, LEFT_EYE_TOP)
    right_brow_eye = dist(RIGHT_BROW_MID, RIGHT_EYE_TOP)
    brow_eye = [
        left_brow_eye,
        right_brow_eye,
        abs(left_brow_eye - right_brow_eye),
    ]

    left_cheek_jaw = dist(LEFT_CHEEK, JAW_LEFT)
    right_cheek_jaw = dist(RIGHT_CHEEK, JAW_RIGHT)
    cheek_jaw = [
        left_cheek_jaw,
        right_cheek_jaw,
        abs(left_cheek_jaw - right_cheek_jaw),
    ]

    return {
        'xy_flatten': np.array(xy_flatten, dtype=np.float32),
        'base_measures': np.array(base_measures, dtype=np.float32),
        'vertical_asymmetry': np.array(vertical_asymmetry, dtype=np.float32),
        'horizontal_asymmetry': np.array(horizontal_asymmetry, dtype=np.float32),
        'eyes': np.array(eye_left_right, dtype=np.float32),
        'mouth': np.array(mouth_commissures, dtype=np.float32),
        'nose-mouth': np.array(nose_mouth, dtype=np.float32),
        'brow-eye': np.array(brow_eye, dtype=np.float32),
        'cheek-jaw': np.array(cheek_jaw, dtype=np.float32),
    }


def symmetry_features(pts: np.ndarray) -> np.ndarray:
    blocks = symmetry_feature_blocks(pts)
    feats = np.concatenate([
        blocks['xy_flatten'],
        blocks['base_measures'],
        blocks['vertical_asymmetry'],
        blocks['horizontal_asymmetry'],
        blocks['eyes'],
        blocks['mouth'],
        blocks['nose-mouth'],
        blocks['brow-eye'],
        blocks['cheek-jaw'],
    ])
    return feats.astype(np.float32)


def symmetry_features_mobile_468(pts: np.ndarray) -> tuple[np.ndarray, dict[str, np.ndarray]]:
    ptsn = pts.copy().astype(np.float32)
    scale = 256.0
    ptsn[:, 0] = (ptsn[:, 0] / scale) - 0.5
    ptsn[:, 1] = (ptsn[:, 1] / scale) - 0.5
    ptsn[:, 2] = ptsn[:, 2] / scale
    xy = ptsn[:, :2].flatten().astype(np.float32)
    yz: list[float] = []
    for left, right in SYMMETRY_PAIRS_468:
        yz.append(float(ptsn[left, 1] - ptsn[right, 1]))
        yz.append(float(ptsn[left, 2] - ptsn[right, 2]))
    mouth = np.array([float(np.arctan2(ptsn[RIGHT_MOUTH, 1] - ptsn[LEFT_MOUTH, 1], ptsn[RIGHT_MOUTH, 0] - ptsn[LEFT_MOUTH, 0]))], dtype=np.float32)
    vec = np.concatenate([xy, np.array(yz, dtype=np.float32), mouth]).astype(np.float32)
    return vec, {
        'xy_flatten': xy,
        'geometry_active_symmetry_yz': np.array(yz, dtype=np.float32),
        'mouth': mouth,
    }


def infer_layout(feature_dim: int, mean: np.ndarray, std: np.ndarray) -> str:
    if feature_dim != 1001 or mean.shape[0] < 4 or std.shape[0] < 4:
        return 'unknown'
    nose_tip_anchor = abs(float(mean[2])) < 1e-9 and abs(float(mean[3])) < 1e-9 and abs(float(std[2]) - 1.0) < 1e-9 and abs(float(std[3]) - 1.0) < 1e-9
    if nose_tip_anchor:
        return 'symmetry_478_956_plus_45'
    return 'mobile_468_936_plus_65'


def parse_model_output(raw_output: np.ndarray, threshold: float, labels: list[str]) -> tuple[float, str]:
    vals = raw_output.reshape(-1)
    if vals.shape[0] == 1:
        value = float(vals[0])
        prob = value if 0 <= value <= 1 else 1.0 / (1.0 + math.exp(-value))
        label = 'palsy' if prob >= threshold else 'normal'
        return prob, label

    if vals.shape[0] == 2:
        palsy_idx = next((i for i, n in enumerate(labels) if n.lower() == 'palsy'), 1)
        exps = np.exp(vals - np.max(vals))
        probs = exps / np.sum(exps)
        prob = float(probs[palsy_idx])
        label = 'palsy' if prob >= threshold else 'normal'
        return prob, label

    raise RuntimeError(f'Unsupported output length: {vals.shape[0]}')


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--image', required=True)
    parser.add_argument('--spec', default='artifacts/feature_spec.json')
    parser.add_argument('--model', default='artifacts/palsy_facemesh_mobile.tflite')
    parser.add_argument('--dump-crop', default='')
    args = parser.parse_args()

    spec = json.loads(Path(args.spec).read_text(encoding='utf-8'))
    feature_dim = int(spec['feature_dim'])
    img_size = int(spec.get('img_size', 256))
    mean = np.array(spec['mean'], dtype=np.float32)
    std = np.array(spec['std'], dtype=np.float32)
    raw_labels = spec.get('labels', ['normal', 'palsy'])
    if isinstance(raw_labels, dict):
        labels = [str(raw_labels[k]) for k in sorted(raw_labels.keys(), key=lambda x: int(x))]
    else:
        labels = [str(x) for x in raw_labels]
    threshold = float(spec.get('classifier_threshold_mobile', spec.get('classifier_threshold', 0.5)))

    image_path = Path(args.image)
    bgr = cv2.imread(str(image_path))
    if bgr is None:
        raise SystemExit(f'No se pudo leer imagen: {image_path}')

    captured_hash = sha256_bytes(image_path.read_bytes())
    clahe_bgr = apply_clahe_like(bgr)
    rgb_full = cv2.cvtColor(clahe_bgr, cv2.COLOR_BGR2RGB)

    first = _mesh_points_px(rgb_full, refine_landmarks=True)

    if first.pts is None:
        out: dict[str, Any] = {
            'schema_version': 1,
            'frame_id': image_path.stem,
            'detected_landmark_count_first_pass': first.count,
            'detected_landmark_count_second_pass': 0,
            'rejection_reason': 'no_face_detected_first_pass',
        }
        print(json.dumps(out, indent=2))
        return

    h, w = rgb_full.shape[:2]
    x1, y1, x2, y2, crop_outside = bbox_from_landmarks_with_margin(first.pts, w, h, margin_ratio=0.20)
    crop = rgb_full[y1:y2, x1:x2]
    if crop.size == 0:
        raise SystemExit('Crop inválido (vacío)')

    resized = cv2.resize(crop, (img_size, img_size), interpolation=cv2.INTER_AREA)
    if args.dump_crop:
        cv2.imwrite(args.dump_crop, cv2.cvtColor(resized, cv2.COLOR_RGB2BGR))

    second = _mesh_points_px(resized, refine_landmarks=True)
    if second.pts is None:
        out = {
            'schema_version': 1,
            'frame_id': image_path.stem,
            'detected_landmark_count_first_pass': first.count,
            'detected_landmark_count_second_pass': second.count,
            'rejection_reason': 'no_face_detected_second_pass',
        }
        print(json.dumps(out, indent=2))
        return

    inferred_layout = infer_layout(feature_dim, mean, std)
    feature_blocks = symmetry_feature_blocks(second.pts)
    features_raw = symmetry_features(second.pts)
    if inferred_layout == 'mobile_468_936_plus_65' and second.count == 468 and feature_dim == 1001:
        features_raw, mobile_blocks = symmetry_features_mobile_468(second.pts)
        feature_blocks = {**feature_blocks, **mobile_blocks}
    elif inferred_layout == 'symmetry_478_956_plus_45' and second.count == 468:
        out = {
            'schema_version': 1,
            'frame_id': image_path.stem,
            'detected_landmark_count_first_pass': first.count,
            'detected_landmark_count_second_pass': second.count,
            'rejection_reason': 'incompatible_runtime_468_vs_spec_478',
            'spec_inferred_layout': inferred_layout,
            'feature_vector_length': int(feature_dim),
        }
        print(json.dumps(out, indent=2))
        return
    if features_raw.shape[0] != feature_dim:
        raise SystemExit(f'Feature length mismatch: got={features_raw.shape[0]} expected={feature_dim}')

    features_norm = (features_raw - mean) / std
    nan_count = int(np.isnan(features_norm).sum())
    inf_count = int(np.isinf(features_norm).sum())
    norm_abs_mean = float(np.mean(np.abs(features_norm)))

    interpreter = load_tflite_interpreter(args.model)
    interpreter.allocate_tensors()
    in_detail = interpreter.get_input_details()[0]
    out_detail = interpreter.get_output_details()[0]
    interpreter.set_tensor(in_detail['index'], features_norm[np.newaxis, :].astype(np.float32))
    interpreter.invoke()
    raw_output = np.array(interpreter.get_tensor(out_detail['index']), dtype=np.float32).reshape(-1)

    final_score, final_label = parse_model_output(raw_output, threshold, labels)

    mirrored_flag = bool(second.pts[LEFT_EYE_OUTER, 0] > second.pts[RIGHT_EYE_OUTER, 0])
    wrong_rotation_flag = bool(second.pts[FOREHEAD, 1] > second.pts[CHIN, 1])
    capture_hash_after = sha256_bytes(image_path.read_bytes())

    result = {
        'schema_version': 1,
        'frame_id': image_path.stem,
        'inference_image_path': str(image_path),
        'detected_landmark_count_first_pass': int(first.count),
        'detected_landmark_count_second_pass': int(second.count),
        'landmarks_final_used': second.pts.astype(float).tolist(),
        'feature_blocks': {k: v.astype(float).tolist() for k, v in feature_blocks.items()},
        'feature_vector_length': int(features_raw.shape[0]),
        'feature_vector_raw': features_raw.astype(float).tolist(),
        'feature_vector_normalized': features_norm.astype(float).tolist(),
        'normalized_vector_min': float(np.min(features_norm)),
        'normalized_vector_max': float(np.max(features_norm)),
        'normalized_vector_mean': float(np.mean(features_norm)),
        'normalized_vector_mean_abs': norm_abs_mean,
        'nan_count': nan_count,
        'inf_count': inf_count,
        'raw_output_tensor': raw_output.astype(float).tolist(),
        'final_score': float(final_score),
        'threshold_used': float(threshold),
        'final_label': str(final_label),
        'rejection_reason': None,
        'validation_flags': {
            'possible_mirror_involuntary': mirrored_flag,
            'possible_wrong_rotation': wrong_rotation_flag,
            'crop_outside_face_bounds': crop_outside,
            'final_inference_image_equals_captured_source': captured_hash == capture_hash_after,
        },
        'debug': {
            'image_path': str(image_path),
            'capture_hash': captured_hash,
            'crop_box_xyxy': [int(x1), int(y1), int(x2), int(y2)],
            'resized_input_size': [int(img_size), int(img_size)],
            'expected_feature_dim': feature_dim,
            'spec_inferred_layout': inferred_layout,
        },
    }

    print(json.dumps(result, indent=2))


if __name__ == '__main__':
    main()
