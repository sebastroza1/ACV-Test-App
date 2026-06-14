#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
ACV Face - Hybrid Live Tester con Ovalo

Arquitectura:
- Geometria facial robusta como base principal.
- Modelo 1 opcional: sano vs caida/asimetria facial.
- Modelo 2 opcional: patron central.
- El modelo central NO decide solo; solo se usa si primero hay caida/asimetria.

IMPORTANTE:
Este archivo reutiliza el script que ya te funciono:
    acv_face_geometric_live_oval.py

Por eso ambos deben estar en la misma carpeta:
    live_testers/
      acv_face_geometric_live_oval.py
      acv_face_hybrid_live_oval.py

Uso:
    python live_testers\acv_face_hybrid_live_oval.py --camera 0

Controles:
    B = calibrar baseline neutro opcional
    R = reset
    D = debug
    Q = salir
"""

from __future__ import annotations

import argparse
import json
import time
from collections import deque
from pathlib import Path
from typing import Dict, Optional, Tuple, List

import cv2
import numpy as np

try:
    import tensorflow as tf
except Exception:
    tf = None

# Reutilizamos la logica que ya funciono correctamente.
try:
    from acv_face_geometric_live_oval import (
        PROJECT_ROOT,
        open_camera,
        create_face_landmarker,
        detect_mediapipe_points,
        pose_metrics,
        oval_check,
        pose_check,
        mediapipe_to_lm68,
        compute_geometry_features,
        compute_asymmetry_score,
        draw_oval,
        draw_bar,
        draw_lines,
        safe_clip01,
        normalize_lm68,
        LM68_PAIRS,
        dist2,
    )
except Exception as exc:
    raise RuntimeError(
        "No pude importar acv_face_geometric_live_oval.py. "
        "Deja este archivo en la misma carpeta live_testers junto al script geometrico que ya funciono."
    ) from exc


# ============================================================
# BUSQUEDA DE MODELOS
# ============================================================

SCRIPT_DIR = Path(__file__).resolve().parent
ROOT = PROJECT_ROOT if "PROJECT_ROOT" in globals() else SCRIPT_DIR.parent

def find_file(filename: str) -> Optional[Path]:
    candidates = [
        ROOT / "models_mobile" / filename,
        ROOT / "models_static_multiclass" / filename,
        ROOT / filename,
        SCRIPT_DIR / filename,
        SCRIPT_DIR / "models_mobile" / filename,
    ]
    for p in candidates:
        if p.exists():
            return p
    try:
        matches = list(ROOT.rglob(filename))
        if matches:
            return matches[0]
    except Exception:
        pass
    return None


STAGE1_MODEL = find_file("stage1_asymmetry_best.tflite")
STAGE1_SCHEMA = find_file("stage1_asymmetry_feature_schema.json")
STAGE2_MODEL = find_file("stage2_central_best.tflite")
STAGE2_SCHEMA = find_file("stage2_central_feature_schema.json")


# ============================================================
# FEATURES 237 PARA MODELOS STAGE1/STAGE2
# ============================================================

def features_for_stage_models(lm68_raw: np.ndarray) -> Dict[str, float]:
    pts = normalize_lm68(lm68_raw)
    f: Dict[str, float] = {}

    for idx, (l, r) in enumerate(LM68_PAIRS):
        left = pts[l]
        right = pts[r]
        f[f"lm68_pair_{idx:02d}_x_mirror_error"] = float(abs(left[0] + right[0]))
        f[f"lm68_pair_{idx:02d}_y_diff"] = float(abs(left[1] - right[1]))
        f[f"lm68_pair_{idx:02d}_euclidean"] = dist2(
            np.array([-left[0], left[1]], dtype=np.float32),
            right,
        )

    # En esta topologia: 48 y 54 son comisuras.
    right_mouth = pts[48]
    left_mouth = pts[54]

    f["mouth_corner_vertical_diff"] = float(left_mouth[1] - right_mouth[1])
    f["mouth_corner_vertical_abs"] = float(abs(left_mouth[1] - right_mouth[1]))
    f["mouth_slope"] = float(np.arctan2(
        left_mouth[1] - right_mouth[1],
        left_mouth[0] - right_mouth[0] + 1e-6,
    ))
    f["mouth_width"] = dist2(right_mouth, left_mouth)
    f["mouth_center_x"] = float((right_mouth[0] + left_mouth[0]) / 2.0)
    f["mouth_center_y"] = float((right_mouth[1] + left_mouth[1]) / 2.0)

    right_upper_lip_y = float(np.mean(pts[[49, 50], 1]))
    left_upper_lip_y = float(np.mean(pts[[52, 53], 1]))
    right_lower_lip_y = float(np.mean(pts[[58, 59], 1]))
    left_lower_lip_y = float(np.mean(pts[[55, 56], 1]))

    f["upper_lip_y_asym"] = float(abs(left_upper_lip_y - right_upper_lip_y))
    f["lower_lip_y_asym"] = float(abs(left_lower_lip_y - right_lower_lip_y))

    right_eye_aperture = float(
        (abs(pts[37, 1] - pts[41, 1]) + abs(pts[38, 1] - pts[40, 1])) / 2.0
    )
    left_eye_aperture = float(
        (abs(pts[43, 1] - pts[47, 1]) + abs(pts[44, 1] - pts[46, 1])) / 2.0
    )

    f["eye_aperture_diff_abs"] = float(abs(left_eye_aperture - right_eye_aperture))
    f["eye_aperture_ratio"] = float((left_eye_aperture + 1e-6) / (right_eye_aperture + 1e-6))

    right_brow_y = float(np.mean(pts[17:22, 1]))
    left_brow_y = float(np.mean(pts[22:27, 1]))
    f["brow_height_diff_abs"] = float(abs(left_brow_y - right_brow_y))

    nose_tip = pts[30]
    chin = pts[8]
    f["nose_tip_x_abs"] = float(abs(nose_tip[0]))
    f["chin_x_abs"] = float(abs(chin[0]))
    f["nose_chin_axis_x_diff_abs"] = float(abs(nose_tip[0] - chin[0]))

    for i in range(68):
        f[f"lm68_{i:02d}_x"] = float(pts[i, 0])
        f[f"lm68_{i:02d}_y"] = float(pts[i, 1])

    return f


# ============================================================
# TFLITE
# ============================================================

class TFLiteBinaryModel:
    def __init__(self, model_path: Optional[Path], schema_path: Optional[Path], name: str):
        self.name = name
        self.enabled = False
        self.feature_cols: List[str] = []

        if tf is None:
            print(f"[WARN] TensorFlow no disponible. {name} desactivado.")
            return

        if model_path is None or schema_path is None:
            print(f"[WARN] No encontre {name}; se usara geometria.")
            return

        if not model_path.exists() or not schema_path.exists():
            print(f"[WARN] Archivos faltantes para {name}; se usara geometria.")
            return

        try:
            schema = json.loads(schema_path.read_text(encoding="utf-8"))
            self.feature_cols = schema["feature_cols"]

            self.interpreter = tf.lite.Interpreter(model_path=str(model_path))
            self.interpreter.allocate_tensors()
            self.input_details = self.interpreter.get_input_details()
            self.output_details = self.interpreter.get_output_details()

            expected = int(self.input_details[0]["shape"][1])
            if expected != len(self.feature_cols):
                print(f"[WARN] {name}: modelo espera {expected}, schema {len(self.feature_cols)}. Desactivado.")
                return

            self.enabled = True
            print(f"[OK] {name} cargado: {model_path}")
        except Exception as exc:
            print(f"[WARN] No pude cargar {name}: {exc}")

    def predict(self, features: Dict[str, float]) -> Tuple[float, int]:
        if not self.enabled:
            return 0.0, -1

        missing = [c for c in self.feature_cols if c not in features]
        x = np.array([[float(features.get(c, 0.0)) for c in self.feature_cols]], dtype=np.float32)

        self.interpreter.set_tensor(self.input_details[0]["index"], x)
        self.interpreter.invoke()
        y = self.interpreter.get_tensor(self.output_details[0]["index"])

        return safe_clip01(float(np.ravel(y)[0])), len(missing)


# ============================================================
# FUSION
# ============================================================

def fuse_scores(
    geom: float,
    model_droop: float,
    model_central: float,
    fsi: float,
    model1_enabled: bool,
    model2_enabled: bool,
    geom_weight: float,
    central_gate: float,
) -> Dict[str, float]:
    geom = safe_clip01(geom)
    model_droop = safe_clip01(model_droop)
    model_central = safe_clip01(model_central)
    fsi = safe_clip01(fsi)

    if model1_enabled:
        droop_final = safe_clip01(geom_weight * geom + (1.0 - geom_weight) * model_droop)
    else:
        droop_final = geom

    # Anti falso positivo:
    # Si la geometria es baja, el modelo no puede levantar demasiado el resultado.
    if geom < 0.25:
        droop_final = min(droop_final, 0.38)
    elif geom < 0.40:
        droop_final = min(droop_final, 0.58)

    if model2_enabled:
        central_support = safe_clip01(0.80 * model_central + 0.20 * fsi)
    else:
        central_support = fsi

    # Central solo se considera si primero hay caida/asimetria.
    central_final = central_support if droop_final >= central_gate else 0.0

    return {
        "droop_final": safe_clip01(droop_final),
        "central_final": safe_clip01(central_final),
        "central_support": safe_clip01(central_support),
    }


def decide_hybrid(
    droop_final: float,
    central_final: float,
    repeat_thr: float,
    suspicious_thr: float,
    positive_thr: float,
    central_thr: float,
) -> Tuple[str, str, Tuple[int, int, int]]:
    if droop_final < repeat_thr:
        return "FACE NEGATIVO", "sin asimetria facial significativa", (0, 200, 0)

    if droop_final < suspicious_thr:
        return "REPETIR", "asimetria baja/intermedia", (0, 255, 255)

    if droop_final >= suspicious_thr and central_final >= central_thr:
        return "SOSPECHA ALTA", "compatible con patron central / posible ACV", (0, 0, 255)

    if droop_final >= positive_thr:
        return "FACE POSITIVO", "asimetria facial alta", (0, 0, 255)

    return "FACE SOSPECHOSO", "asimetria facial detectada", (0, 165, 255)


# ============================================================
# MAIN
# ============================================================

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--camera", type=int, default=-1)
    parser.add_argument("--width", type=int, default=960)
    parser.add_argument("--height", type=int, default=540)
    parser.add_argument("--smooth", type=int, default=12)

    parser.add_argument("--repeat-thr", type=float, default=0.25)
    parser.add_argument("--suspicious-thr", type=float, default=0.45)
    parser.add_argument("--positive-thr", type=float, default=0.65)
    parser.add_argument("--central-thr", type=float, default=0.80)
    parser.add_argument("--central-gate", type=float, default=0.45)

    parser.add_argument("--geom-weight", type=float, default=0.75, help="peso de geometria en caida final")
    parser.add_argument("--mirror", action="store_true")
    parser.add_argument("--loose-pose", action="store_true")
    args = parser.parse_args()

    strict_pose = not args.loose_pose

    print(f"[INFO] Stage1 model:  {STAGE1_MODEL}")
    print(f"[INFO] Stage1 schema: {STAGE1_SCHEMA}")
    print(f"[INFO] Stage2 model:  {STAGE2_MODEL}")
    print(f"[INFO] Stage2 schema: {STAGE2_SCHEMA}")

    stage1 = TFLiteBinaryModel(STAGE1_MODEL, STAGE1_SCHEMA, "Modelo 1 caida general")
    stage2 = TFLiteBinaryModel(STAGE2_MODEL, STAGE2_SCHEMA, "Modelo 2 patron central")

    cap = open_camera(args.camera, args.width, args.height)
    detector = create_face_landmarker()

    hist_geom = deque(maxlen=max(1, args.smooth))
    hist_m1 = deque(maxlen=max(1, args.smooth))
    hist_m2 = deque(maxlen=max(1, args.smooth))
    hist_droop = deque(maxlen=max(1, args.smooth))
    hist_central = deque(maxlen=max(1, args.smooth))
    fps_hist = deque(maxlen=20)

    baseline: Optional[Dict[str, float]] = None
    baseline_collecting = False
    baseline_start = 0.0
    baseline_samples: List[Dict[str, float]] = []

    debug = False
    last_time = time.time()
    start_ms = int(time.time() * 1000)

    print("[OK] Hybrid tester iniciado.")
    print("[INFO] B baseline opcional | R reset | D debug | Q salir")

    with detector:
        while True:
            ok, frame = cap.read()
            if not ok or frame is None:
                break

            now = time.time()
            fps_hist.append(1.0 / max(1e-6, now - last_time))
            last_time = now
            fps = float(np.mean(fps_hist))

            timestamp_ms = int(time.time() * 1000) - start_ms
            mp_points = detect_mediapipe_points(detector, frame, timestamp_ms)

            display = frame.copy()
            if args.mirror:
                display = cv2.flip(display, 1)

            valid = False
            oval_ok = False
            pose_ok = False
            quality_msg = "Coloque su rostro dentro del ovalo"
            pose = {}
            oval_values = {}
            geom_features = {}
            geom_parts = {}
            missing1 = missing2 = -1
            raw_m1 = raw_m2 = 0.0
            fsi = 0.0
            geom_score = 0.0
            droop_final = 0.0
            central_final = 0.0
            central_support = 0.0

            if mp_points is not None:
                pose = pose_metrics(mp_points)
                oval_ok, oval_msg, oval_values = oval_check(mp_points, frame.shape, strict=strict_pose)
                pose_ok, pose_msg = pose_check(pose, strict=strict_pose)

                if not oval_ok:
                    quality_msg = oval_msg
                    hist_geom.clear(); hist_m1.clear(); hist_m2.clear(); hist_droop.clear(); hist_central.clear()
                elif not pose_ok:
                    quality_msg = pose_msg
                    hist_geom.clear(); hist_m1.clear(); hist_m2.clear(); hist_droop.clear(); hist_central.clear()
                else:
                    quality_msg = "Capturando rostro correctamente"

                    lm68 = mediapipe_to_lm68(mp_points)

                    geom_features = compute_geometry_features(lm68)
                    geom_parts = compute_asymmetry_score(geom_features, baseline=baseline)
                    geom_score = float(geom_parts["score"])
                    fsi = float(geom_features.get("forehead_sparing_index", 0.0))

                    model_features = features_for_stage_models(lm68)
                    raw_m1, missing1 = stage1.predict(model_features)
                    raw_m2, missing2 = stage2.predict(model_features)

                    if baseline_collecting:
                        baseline_samples.append(geom_features)

                    fused = fuse_scores(
                        geom=geom_score,
                        model_droop=raw_m1,
                        model_central=raw_m2,
                        fsi=fsi,
                        model1_enabled=stage1.enabled,
                        model2_enabled=stage2.enabled,
                        geom_weight=args.geom_weight,
                        central_gate=args.central_gate,
                    )
                    droop_final = fused["droop_final"]
                    central_final = fused["central_final"]
                    central_support = fused["central_support"]

                    hist_geom.append(geom_score)
                    hist_m1.append(raw_m1)
                    hist_m2.append(raw_m2)
                    hist_droop.append(droop_final)
                    hist_central.append(central_final)

                    if len(hist_droop) >= max(3, args.smooth // 2):
                        geom_score = float(np.mean(hist_geom))
                        raw_m1 = float(np.mean(hist_m1))
                        raw_m2 = float(np.mean(hist_m2))
                        droop_final = float(np.mean(hist_droop))
                        central_final = float(np.mean(hist_central))
                        valid = True
                    else:
                        quality_msg = f"Estabilizando captura {len(hist_droop)}/{max(3, args.smooth // 2)}"
            else:
                hist_geom.clear(); hist_m1.clear(); hist_m2.clear(); hist_droop.clear(); hist_central.clear()

            # Fin baseline
            if baseline_collecting and (now - baseline_start >= 2.0):
                baseline_collecting = False
                if len(baseline_samples) >= 8:
                    keys = [k for k, v in baseline_samples[0].items() if isinstance(v, (int, float))]
                    baseline = {
                        k: float(np.median([sample[k] for sample in baseline_samples]))
                        for k in keys
                    }
                    hist_geom.clear(); hist_m1.clear(); hist_m2.clear(); hist_droop.clear(); hist_central.clear()
                    print("[OK] Baseline calibrado con rostro neutro.")
                else:
                    print("[WARN] Baseline fallido: pocas muestras validas.")
                baseline_samples = []

            draw_oval(display, oval_ok and pose_ok, quality_msg)

            if baseline_collecting:
                remaining = max(0.0, 2.0 - (now - baseline_start))
                cv2.rectangle(display, (20, 48), (display.shape[1] - 20, 82), (0, 0, 0), -1)
                cv2.putText(display, f"CALIBRANDO BASELINE NEUTRO... {remaining:.1f}s", (30, 72),
                            cv2.FONT_HERSHEY_SIMPLEX, 0.65, (0, 255, 255), 2, cv2.LINE_AA)

            if valid:
                title, msg, color = decide_hybrid(
                    droop_final,
                    central_final,
                    repeat_thr=args.repeat_thr,
                    suspicious_thr=args.suspicious_thr,
                    positive_thr=args.positive_thr,
                    central_thr=args.central_thr,
                )

                draw_bar(display, "Geometria", geom_score, 30, 72, (0, 165, 255))

                if stage1.enabled:
                    draw_bar(display, "Modelo caida", raw_m1, 30, 124, (0, 165, 255))
                else:
                    cv2.putText(display, "Modelo caida: N/A", (30, 135),
                                cv2.FONT_HERSHEY_SIMPLEX, 0.58, (180, 180, 180), 2, cv2.LINE_AA)

                draw_bar(display, "Caida final", droop_final, 30, 176,
                         (0, 0, 255) if droop_final >= args.suspicious_thr else (0, 200, 0))

                if stage2.enabled:
                    draw_bar(display, "Modelo central", raw_m2, 30, 228, (255, 120, 0))
                else:
                    cv2.putText(display, "Modelo central: N/A", (30, 239),
                                cv2.FONT_HERSHEY_SIMPLEX, 0.58, (180, 180, 180), 2, cv2.LINE_AA)

                draw_bar(display, "Central final", central_final, 30, 280,
                         (0, 0, 255) if central_final >= args.central_thr else (255, 120, 0))

                cv2.putText(display, title, (30, 352), cv2.FONT_HERSHEY_SIMPLEX, 0.95, color, 2, cv2.LINE_AA)
                cv2.putText(display, msg, (30, 386), cv2.FONT_HERSHEY_SIMPLEX, 0.58, color, 1, cv2.LINE_AA)

                baseline_text = "SI" if baseline is not None else "NO"
                side_text = geom_features.get("estimated_side", "no_claro")

                lines = [
                    f"Lado estimado: {side_text} | Baseline: {baseline_text}",
                    f"Central solo valido si caida final >= {args.central_gate:.2f}",
                    "Prototipo FAST Face, no diagnostico medico.",
                ]

                if debug:
                    lines += [
                        f"FSI={fsi:.2f} central_support={central_support:.2f} missing m1={missing1} m2={missing2}",
                        f"geom mouth_v={geom_features.get('mouth_vertical_abs',0):.3f} slope={geom_features.get('mouth_slope_abs',0):.3f} "
                        f"mouth_x={geom_features.get('mouth_center_x_abs',0):.3f}",
                        f"eye={geom_features.get('eye_aperture_diff',0):.3f} brow={geom_features.get('brow_height_diff',0):.3f} "
                        f"axis={geom_features.get('nose_chin_axis_diff',0):.3f}",
                        f"pose roll={pose.get('roll_deg',0):.2f} nose={pose.get('nose_offset_norm',0):.3f} "
                        f"z={pose.get('cheek_z_norm',0):.3f} ratio={pose.get('cheek_ratio',0):.3f}",
                    ]

                draw_lines(display, lines, 30, 416, scale=0.46)
            else:
                if debug and (pose or oval_values):
                    draw_lines(display, [
                        f"oval_ok={oval_ok} pose_ok={pose_ok}",
                        f"pose roll={pose.get('roll_deg',0):.2f} nose={pose.get('nose_offset_norm',0):.3f} "
                        f"z={pose.get('cheek_z_norm',0):.3f} ratio={pose.get('cheek_ratio',0):.3f}",
                        f"oval nose={oval_values.get('nose',0):.2f} face_center={oval_values.get('face_center',0):.2f} "
                        f"mouth={oval_values.get('mouth_center',0):.2f}",
                    ], 30, 110, color=(0, 255, 255))

            draw_lines(display, [
                f"Calidad: {quality_msg} | FPS: {fps:.1f}",
                "B baseline neutro | R reset | D debug | Q salir",
            ], 30, display.shape[0] - 45, scale=0.50)

            cv2.imshow("ACV Face Hybrid Live + Ovalo", display)

            key = cv2.waitKey(1) & 0xFF
            if key in (ord("q"), ord("Q")):
                break
            if key in (ord("d"), ord("D")):
                debug = not debug
                print(f"[INFO] Debug = {debug}")
            if key in (ord("r"), ord("R")):
                baseline = None
                baseline_collecting = False
                baseline_samples = []
                hist_geom.clear(); hist_m1.clear(); hist_m2.clear(); hist_droop.clear(); hist_central.clear()
                print("[INFO] Reset: promedio y baseline eliminados.")
            if key in (ord("b"), ord("B")):
                baseline_collecting = True
                baseline_start = time.time()
                baseline_samples = []
                hist_geom.clear(); hist_m1.clear(); hist_m2.clear(); hist_droop.clear(); hist_central.clear()
                print("[INFO] Baseline iniciado: mantenga rostro neutro 2 segundos.")

    cap.release()
    cv2.destroyAllWindows()


if __name__ == "__main__":
    main()
