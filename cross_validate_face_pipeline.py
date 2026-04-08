#!/usr/bin/env python3
"""Comparación cruzada: training-compatible (Python) vs debug export móvil."""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any

import numpy as np


def _load(path: str) -> dict[str, Any]:
    return json.loads(Path(path).read_text(encoding='utf-8'))


def _mean_abs_diff(a: np.ndarray, b: np.ndarray) -> float:
    return float(np.mean(np.abs(a - b)))


def _infer_divergence_stage(train: dict[str, Any], mobile: dict[str, Any], score_diff: float) -> str:
    if train.get('rejection_reason') or mobile.get('rejection_reason'):
        return 'decode/preprocess/landmarks'
    if int(train.get('detected_landmark_count_first_pass', -1)) != int(mobile.get('first_pass_landmarks_count', -1)):
        return 'landmarks_first_pass'
    if int(train.get('detected_landmark_count_second_pass', -1)) != int(mobile.get('second_pass_landmarks_count', -1)):
        return 'landmarks_second_pass'
    if int(train.get('feature_vector_length', -1)) != int(mobile.get('feature_vector_length', -1)):
        return 'feature_builder'
    if int(train.get('nan_count', 0)) != int(mobile.get('nan_count', 0)) or int(train.get('inf_count', 0)) != int(mobile.get('inf_count', 0)):
        return 'normalization'
    if score_diff > 0.05:
        return 'tflite_parsing_or_input_distribution'
    return 'match_ok'


def _compare_blocks(train: dict[str, Any], mobile: dict[str, Any]) -> dict[str, Any]:
    out: dict[str, Any] = {}
    train_blocks = train.get('feature_blocks') or {}
    mobile_blocks = mobile.get('feature_blocks') or {}
    all_names = sorted(set(train_blocks.keys()) | set(mobile_blocks.keys()))
    for name in all_names:
        t = train_blocks.get(name)
        m = mobile_blocks.get(name)
        if t is None or m is None:
            out[name] = {'status': 'missing_on_one_side'}
            continue
        t_arr = np.array(t, dtype=np.float32)
        m_arr = np.array(m, dtype=np.float32)
        if t_arr.shape != m_arr.shape:
            out[name] = {'status': 'shape_mismatch', 'train_shape': list(t_arr.shape), 'mobile_shape': list(m_arr.shape)}
            continue
        out[name] = {
            'status': 'ok',
            'mean_abs_diff': _mean_abs_diff(t_arr, m_arr),
            'max_abs_diff': float(np.max(np.abs(t_arr - m_arr))),
        }
    return out


def _first_divergent_block(block_diffs: dict[str, Any], threshold: float = 0.02) -> str | None:
    order = [
        'xy_flatten',
        'base_measures',
        'vertical_asymmetry',
        'horizontal_asymmetry',
        'eyes',
        'mouth',
        'nose-mouth',
        'brow-eye',
        'cheek-jaw',
    ]
    for name in order:
        item = block_diffs.get(name)
        if not item:
            continue
        if item.get('status') != 'ok':
            return name
        if float(item.get('mean_abs_diff', 0.0)) > threshold:
            return name
    return None


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--training-json', required=True, help='Salida de validate_mobile_pipeline.py para la imagen fija')
    parser.add_argument('--mobile-json', required=True, help='Archivo face_frame_debug_<id>.json exportado por la app móvil')
    parser.add_argument('--score-diff-warn', type=float, default=0.05)
    args = parser.parse_args()

    train = _load(args.training_json)
    mobile = _load(args.mobile_json)

    train_raw = np.array(train.get('feature_vector_raw', []), dtype=np.float32)
    mobile_raw = np.array(mobile.get('feature_vector_raw', []), dtype=np.float32)
    train_norm = np.array(train.get('feature_vector_normalized', []), dtype=np.float32)
    mobile_norm = np.array(mobile.get('feature_vector_normalized', []), dtype=np.float32)

    raw_diff = _mean_abs_diff(train_raw, mobile_raw) if train_raw.size and train_raw.shape == mobile_raw.shape else None
    norm_diff = _mean_abs_diff(train_norm, mobile_norm) if train_norm.size and train_norm.shape == mobile_norm.shape else None

    train_score = float(train.get('final_score', 0.0))
    mobile_score = float(mobile.get('final_score', 0.0))
    score_diff = abs(train_score - mobile_score)
    stage = _infer_divergence_stage(train, mobile, score_diff)

    block_diffs = _compare_blocks(train, mobile)
    first_divergent = _first_divergent_block(block_diffs)

    result = {
        'schema_version': 1,
        'checks': {
            'training_vector_length': int(train.get('feature_vector_length', -1)),
            'mobile_vector_length': int(mobile.get('feature_vector_length', -1)),
            'training_nan_count': int(train.get('nan_count', -1)),
            'mobile_nan_count': int(mobile.get('nan_count', -1)),
            'training_inf_count': int(train.get('inf_count', -1)),
            'mobile_inf_count': int(mobile.get('inf_count', -1)),
            'training_threshold': float(train.get('threshold_used', -1)),
            'mobile_threshold': float(mobile.get('threshold_used', -1)),
        },
        'diffs': {
            'mean_abs_diff_raw_features': raw_diff,
            'mean_abs_diff_normalized_features': norm_diff,
            'final_score_diff_abs': score_diff,
            'training_final_score': train_score,
            'mobile_final_score': mobile_score,
            'training_final_label': train.get('final_label'),
            'mobile_final_label': mobile.get('final_label'),
        },
        'block_diffs': block_diffs,
        'first_divergent_block': first_divergent,
        'divergence_stage': stage,
        'acceptance': {
            'vector_length_1001_both': int(train.get('feature_vector_length', -1)) == 1001
            and int(mobile.get('feature_vector_length', -1)) == 1001,
            'nan_inf_zero_both': int(train.get('nan_count', 1)) == 0
            and int(train.get('inf_count', 1)) == 0
            and int(mobile.get('nan_count', 1)) == 0
            and int(mobile.get('inf_count', 1)) == 0,
            'threshold_037_both': abs(float(train.get('threshold_used', 0)) - 0.37) < 1e-9
            and abs(float(mobile.get('threshold_used', 0)) - 0.37) < 1e-9,
            'score_diff_small': score_diff <= float(args.score_diff_warn),
        },
    }

    print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()
