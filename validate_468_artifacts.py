#!/usr/bin/env python3
"""Validación de configuración/artefactos 468 y ejecución de inferencia."""

from __future__ import annotations

import argparse
import json
import subprocess
from pathlib import Path


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--config', default='assets/config/app_config_468.json')
    parser.add_argument('--image', required=True)
    parser.add_argument('--validator', default='validate_mobile_pipeline.py')
    args = parser.parse_args()

    config = json.loads(Path(args.config).read_text(encoding='utf-8'))
    face_cfg = config['face']
    if int(face_cfg['expectedLandmarkCount']) != 468:
        raise SystemExit('expectedLandmarkCount!=468')

    spec_path = Path(face_cfg['featureSpecAssetPath'])
    if not spec_path.exists():
        raise SystemExit(f'feature spec not found: {spec_path}')
    spec = json.loads(spec_path.read_text(encoding='utf-8'))

    expected_vector_length = int(face_cfg['expectedVectorLength'])
    feature_dim = int(spec['feature_dim'])
    if feature_dim != expected_vector_length:
        raise SystemExit(f'feature_dim mismatch: spec={feature_dim} config={expected_vector_length}')

    model_path = Path(face_cfg['modelAssetPath'])
    if not model_path.exists():
        raise SystemExit(f'model not found: {model_path}')

    cmd = [
        'python',
        args.validator,
        '--image',
        args.image,
        '--spec',
        str(spec_path),
        '--model',
        str(model_path),
    ]
    output = subprocess.check_output(cmd, text=True)
    payload = json.loads(output)

    if payload.get('feature_vector_length') != feature_dim:
        raise SystemExit('runtime feature_vector_length mismatch')
    if payload.get('nan_count', 0) != 0 or payload.get('inf_count', 0) != 0:
        raise SystemExit('invalid normalized values (NaN/Inf)')
    if 'final_score' not in payload or 'final_label' not in payload:
        raise SystemExit('missing final inference fields')

    result = {
        'expectedLandmarkCount': int(face_cfg['expectedLandmarkCount']),
        'expectedVectorLength': expected_vector_length,
        'feature_dim_spec': feature_dim,
        'detected_landmark_count_first_pass': payload.get('detected_landmark_count_first_pass'),
        'detected_landmark_count_second_pass': payload.get('detected_landmark_count_second_pass'),
        'feature_vector_length': payload.get('feature_vector_length'),
        'final_score': payload.get('final_score'),
        'threshold_used': payload.get('threshold_used'),
        'final_label': payload.get('final_label'),
        'validation_status': 'ok',
    }
    print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()
