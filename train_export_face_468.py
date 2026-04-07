#!/usr/bin/env python3
"""Entrenamiento/exportación de modelo Face compatible con 468 landmarks (936+65)."""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

import numpy as np
import tensorflow as tf
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import StandardScaler


SYMMETRY_PAIRS_468 = [
    (33, 263), (133, 362), (159, 386), (145, 374), (70, 300), (63, 293),
    (105, 334), (66, 296), (55, 285), (46, 276), (50, 280), (52, 282),
    (61, 291), (40, 270), (39, 269), (37, 267), (0, 17), (13, 14),
    (78, 308), (95, 324), (88, 318), (178, 402), (87, 317), (84, 314),
    (181, 405), (146, 375), (91, 321), (181, 405), (172, 397), (136, 365),
    (150, 379), (149, 378),
]


def normalize_landmarks_468(points_xyz: np.ndarray) -> np.ndarray:
    pts = points_xyz.astype(np.float32).copy()
    pts[:, 0] = pts[:, 0] - 0.5
    pts[:, 1] = pts[:, 1] - 0.5
    return pts


def build_features_468(points_xyz: np.ndarray) -> np.ndarray:
    if points_xyz.shape != (468, 3):
        raise ValueError(f"Expected (468,3), got {points_xyz.shape}")

    pts = normalize_landmarks_468(points_xyz)

    xy = np.empty((468 * 2,), dtype=np.float32)
    xy[0::2] = pts[:, 0]
    xy[1::2] = pts[:, 1]

    geom = []
    for left, right in SYMMETRY_PAIRS_468:
        l = pts[left]
        r = pts[right]
        geom.append(float(l[1] - r[1]))
        geom.append(float(l[2] - r[2]))

    mouth_left = pts[61]
    mouth_right = pts[291]
    geom.append(float(math.atan2(mouth_right[1] - mouth_left[1], mouth_right[0] - mouth_left[0])))

    vector = np.concatenate([xy, np.asarray(geom, dtype=np.float32)], axis=0).astype(np.float32)
    if vector.shape[0] != 1001:
        raise RuntimeError(f"Invalid feature length {vector.shape[0]} (expected 1001)")
    return vector


def build_dataset(landmarks: np.ndarray, labels: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    if landmarks.ndim != 3 or landmarks.shape[1:] != (468, 3):
        raise ValueError(f"landmarks must be [N,468,3], got {landmarks.shape}")
    if labels.ndim != 1 or labels.shape[0] != landmarks.shape[0]:
        raise ValueError(f"labels must be [N], got {labels.shape}")

    x = np.stack([build_features_468(sample) for sample in landmarks], axis=0).astype(np.float32)
    y = labels.astype(np.float32)
    return x, y


def build_model(input_dim: int) -> tf.keras.Model:
    model = tf.keras.Sequential([
        tf.keras.layers.Input(shape=(input_dim,)),
        tf.keras.layers.Dense(256, activation='relu'),
        tf.keras.layers.Dropout(0.2),
        tf.keras.layers.Dense(128, activation='relu'),
        tf.keras.layers.Dropout(0.2),
        tf.keras.layers.Dense(1, activation='sigmoid'),
    ])
    model.compile(
        optimizer=tf.keras.optimizers.Adam(learning_rate=1e-3),
        loss='binary_crossentropy',
        metrics=[tf.keras.metrics.AUC(name='auc'), tf.keras.metrics.Precision(name='precision'), tf.keras.metrics.Recall(name='recall')],
    )
    return model


def best_threshold(y_true: np.ndarray, y_prob: np.ndarray) -> tuple[float, float]:
    thresholds = np.linspace(0.1, 0.9, 161)
    best_t = 0.5
    best_f1 = -1.0
    for t in thresholds:
        y_pred = (y_prob >= t).astype(np.int32)
        tp = float(((y_pred == 1) & (y_true == 1)).sum())
        fp = float(((y_pred == 1) & (y_true == 0)).sum())
        fn = float(((y_pred == 0) & (y_true == 1)).sum())
        precision = tp / (tp + fp + 1e-9)
        recall = tp / (tp + fn + 1e-9)
        f1 = (2 * precision * recall) / (precision + recall + 1e-9)
        if f1 > best_f1:
            best_f1 = f1
            best_t = float(t)
    return best_t, float(best_f1)


def export_tflite(model: tf.keras.Model, out_path: Path) -> None:
    converter = tf.lite.TFLiteConverter.from_keras_model(model)
    converter.optimizations = [tf.lite.Optimize.DEFAULT]
    tflite_bytes = converter.convert()
    out_path.write_bytes(tflite_bytes)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--dataset-npz', required=True, help='NPZ con keys: landmarks[N,468,3], labels[N]')
    parser.add_argument('--out-dir', default='artifacts')
    parser.add_argument('--epochs', type=int, default=40)
    parser.add_argument('--batch-size', type=int, default=64)
    parser.add_argument('--export-keras', action='store_true')
    args = parser.parse_args()

    out_dir = Path(args.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)

    data = np.load(args.dataset_npz)
    landmarks = data['landmarks']
    labels = data['labels']

    x, y = build_dataset(landmarks, labels)
    x_train, x_val, y_train, y_val = train_test_split(x, y, test_size=0.2, random_state=42, stratify=y)

    scaler = StandardScaler()
    x_train_norm = scaler.fit_transform(x_train).astype(np.float32)
    x_val_norm = scaler.transform(x_val).astype(np.float32)

    model = build_model(input_dim=x.shape[1])
    model.fit(
        x_train_norm,
        y_train,
        validation_data=(x_val_norm, y_val),
        epochs=args.epochs,
        batch_size=args.batch_size,
        verbose=2,
    )

    val_prob = model.predict(x_val_norm, verbose=0).reshape(-1)
    threshold, val_f1 = best_threshold(y_val, val_prob)

    tflite_path = out_dir / 'palsy_facemesh_mobile_468.tflite'
    export_tflite(model, tflite_path)

    if args.export_keras:
        keras_path = out_dir / 'palsy_facemesh_mobile_468.keras'
        model.save(keras_path)

    spec = {
        'feature_dim': int(x.shape[1]),
        'img_size': 256,
        'classifier_threshold_mobile': float(threshold),
        'mean': scaler.mean_.astype(np.float32).tolist(),
        'std': scaler.scale_.astype(np.float32).tolist(),
        'labels': ['normal', 'palsy'],
        'pipeline': {
            'landmark_count': 468,
            'feature_layout': 'xy_468_plus_symmetry65',
            'vector_dim': int(x.shape[1]),
        },
        'validation': {
            'best_threshold': float(threshold),
            'best_f1': float(val_f1),
            'n_train': int(x_train.shape[0]),
            'n_val': int(x_val.shape[0]),
        },
    }
    spec_path = out_dir / 'feature_spec_468.json'
    spec_path.write_text(json.dumps(spec, ensure_ascii=False, indent=2), encoding='utf-8')

    summary = {
        'model_tflite': str(tflite_path),
        'feature_spec': str(spec_path),
        'landmark_count': 468,
        'feature_dim': int(x.shape[1]),
        'threshold_mobile': float(threshold),
        'validation_f1': float(val_f1),
    }
    (out_dir / 'training_summary_468.json').write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding='utf-8')

    print(json.dumps(summary, indent=2, ensure_ascii=False))


if __name__ == '__main__':
    main()
