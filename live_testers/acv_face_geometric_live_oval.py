#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
ACV Face - Geometric Live Tester con Ovalo

Objetivo:
    Probar deteccion de caida/asimetria facial SIN modelo IA.
    Usa solo geometria facial robusta con MediaPipe Face Landmarker.

Este script sirve para validar si la camara + landmarks + ovalo pueden detectar
asimetria facial de forma mas estable que el modelo actual.

Flujo:
    1. Abre camara.
    2. Dibuja un ovalo tipo app movil.
    3. Solo mide si el rostro esta bien centrado.
    4. Corrige inclinacion de cabeza usando ojos.
    5. Calcula score geometrico de asimetria:
        - caida vertical de comisuras
        - pendiente de boca
        - desviacion centro boca
        - eje nariz-menton
        - asimetria ocular
        - asimetria de cejas
        - simetria global espejo
    6. Entrega:
        - Face negativo
        - Repetir
        - Face sospechoso
        - Face positivo por asimetria

No diagnostica ACV. Es un prototipo del componente Face del test FAST.

Uso:
    python live_testers/acv_face_geometric_live_oval.py --camera 0

Si no sabes la camara:
    python live_testers/acv_face_geometric_live_oval.py --camera -1

Controles:
    B = calibrar baseline opcional con rostro normal
    R = reset promedio/baseline
    D = debug
    Q = salir

Recomendacion:
    - Prueba primero sin tocar nada, rostro relajado.
    - Luego simula una caida unilateral de boca.
    - Si quieres, presiona B con rostro normal para restar asimetria natural.
"""

from __future__ import annotations

import argparse
import math
import os
import time
import urllib.request
from collections import deque
from pathlib import Path
from typing import Dict, Optional, Tuple, List

os.environ["TF_CPP_MIN_LOG_LEVEL"] = "2"

import cv2
import numpy as np

import mediapipe as mp
from mediapipe.tasks import python
from mediapipe.tasks.python import vision


# ============================================================
# RUTAS
# ============================================================

SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = SCRIPT_DIR.parent if SCRIPT_DIR.name.lower() == "live_testers" else SCRIPT_DIR

MODEL_DIR_CANDIDATES = [
    PROJECT_ROOT / "models_static_multiclass",
    PROJECT_ROOT / "models_mobile",
    SCRIPT_DIR / "models_static_multiclass",
    SCRIPT_DIR / "models_mobile",
]

FACE_LANDMARKER_TASK = None
for d in MODEL_DIR_CANDIDATES:
    candidate = d / "face_landmarker.task"
    if candidate.exists():
        FACE_LANDMARKER_TASK = candidate
        break

if FACE_LANDMARKER_TASK is None:
    FACE_LANDMARKER_TASK = PROJECT_ROOT / "models_static_multiclass" / "face_landmarker.task"

FACE_LANDMARKER_URL = (
    "https://storage.googleapis.com/mediapipe-models/"
    "face_landmarker/face_landmarker/float16/latest/face_landmarker.task"
)

CAMERA_BACKENDS = [
    ("CAP_DSHOW", cv2.CAP_DSHOW),
    ("CAP_MSMF", cv2.CAP_MSMF),
    ("CAP_ANY", cv2.CAP_ANY),
]


# ============================================================
# MAPEO MEDIAPIPE -> 68 LANDMARKS
# ============================================================

MP_TO_LM68 = [
    # 0-16 mandibula
    127, 234, 93, 132, 58, 172, 136, 150, 152, 379, 365, 397, 288, 361, 323, 454, 356,

    # 17-21 ceja derecha en imagen
    70, 63, 105, 66, 107,

    # 22-26 ceja izquierda en imagen
    336, 296, 334, 293, 300,

    # 27-30 puente nariz
    168, 6, 197, 195,

    # 31-35 base nariz
    98, 97, 2, 326, 327,

    # 36-41 ojo derecho en imagen
    33, 160, 158, 133, 153, 144,

    # 42-47 ojo izquierdo en imagen
    362, 385, 387, 263, 373, 380,

    # 48-59 boca externa
    61, 185, 40, 13, 267, 409, 291, 375, 321, 14, 91, 146,

    # 60-67 boca interna
    78, 191, 80, 81, 308, 311, 402, 178,
]

# Pares de simetria: lado derecho imagen / lado izquierdo imagen.
LM68_PAIRS = [
    (0, 16), (1, 15), (2, 14), (3, 13), (4, 12), (5, 11), (6, 10), (7, 9),
    (17, 26), (18, 25), (19, 24), (20, 23), (21, 22),
    (31, 35), (32, 34),
    (36, 45), (37, 44), (38, 43), (39, 42), (40, 47), (41, 46),
    (48, 54), (49, 53), (50, 52), (55, 59), (56, 58),
    (60, 64), (61, 63), (65, 67),
]


# ============================================================
# UTILIDADES
# ============================================================

def safe_clip01(v: float) -> float:
    return max(0.0, min(1.0, float(v)))


def rotate_points(points_xy: np.ndarray, angle_rad: float) -> np.ndarray:
    c, s = math.cos(angle_rad), math.sin(angle_rad)
    rot = np.array([[c, -s], [s, c]], dtype=np.float32)
    return points_xy @ rot.T


def dist2(a: np.ndarray, b: np.ndarray) -> float:
    return float(np.linalg.norm(a - b))


def mediapipe_to_lm68(mp_points: np.ndarray) -> np.ndarray:
    return mp_points[MP_TO_LM68, :2].astype(np.float32)


def normalize_lm68(lm68_xy: np.ndarray) -> np.ndarray:
    """
    Corrige roll:
    - centra en ojos
    - rota para ojos horizontales
    - escala por distancia interocular
    """
    pts = lm68_xy.astype(np.float32).copy()

    right_eye = pts[36:42].mean(axis=0)
    left_eye = pts[42:48].mean(axis=0)

    center = (right_eye + left_eye) / 2.0
    pts = pts - center

    eye_vec = left_eye - right_eye
    angle = math.atan2(float(eye_vec[1]), float(eye_vec[0]))
    pts = rotate_points(pts, -angle)

    scale = float(np.linalg.norm(eye_vec)) + 1e-6
    pts = pts / scale

    return pts


# ============================================================
# GEOMETRIA DE ASIMETRIA
# ============================================================

def compute_geometry_features(lm68_raw: np.ndarray) -> Dict[str, float]:
    """
    Retorna features interpretables.
    Todas quedan normalizadas por distancia interocular.
    """
    pts = normalize_lm68(lm68_raw)

    # Boca
    right_mouth = pts[48]  # derecha imagen
    left_mouth = pts[54]   # izquierda imagen

    mouth_vertical_diff = float(left_mouth[1] - right_mouth[1])
    mouth_vertical_abs = abs(mouth_vertical_diff)
    mouth_slope_abs = abs(float(math.atan2(
        left_mouth[1] - right_mouth[1],
        left_mouth[0] - right_mouth[0] + 1e-6
    )))

    mouth_width = dist2(right_mouth, left_mouth)
    mouth_center = (right_mouth + left_mouth) / 2.0
    mouth_center_x_abs = abs(float(mouth_center[0]))

    # Labios
    right_upper_lip_y = float(np.mean(pts[[49, 50], 1]))
    left_upper_lip_y = float(np.mean(pts[[52, 53], 1]))
    right_lower_lip_y = float(np.mean(pts[[58, 59], 1]))
    left_lower_lip_y = float(np.mean(pts[[55, 56], 1]))
    upper_lip_y_asym = abs(left_upper_lip_y - right_upper_lip_y)
    lower_lip_y_asym = abs(left_lower_lip_y - right_lower_lip_y)

    # Ojos
    right_eye_aperture = float(
        (abs(pts[37, 1] - pts[41, 1]) + abs(pts[38, 1] - pts[40, 1])) / 2.0
    )
    left_eye_aperture = float(
        (abs(pts[43, 1] - pts[47, 1]) + abs(pts[44, 1] - pts[46, 1])) / 2.0
    )
    eye_aperture_diff = abs(left_eye_aperture - right_eye_aperture)

    # Cejas
    right_brow_y = float(np.mean(pts[17:22, 1]))
    left_brow_y = float(np.mean(pts[22:27, 1]))
    brow_height_diff = abs(left_brow_y - right_brow_y)

    # Eje nariz-menton
    nose_tip = pts[30]
    chin = pts[8]
    nose_x_abs = abs(float(nose_tip[0]))
    chin_x_abs = abs(float(chin[0]))
    nose_chin_axis_diff = abs(float(nose_tip[0] - chin[0]))

    # Simetria global espejo
    mirror_errors = []
    y_diffs = []
    for a, b in LM68_PAIRS:
        pa = pts[a]
        pb = pts[b]
        mirror_errors.append(abs(float(pa[0] + pb[0])))
        y_diffs.append(abs(float(pa[1] - pb[1])))

    mirror_mean = float(np.mean(mirror_errors))
    mirror_max = float(np.max(mirror_errors))
    ydiff_mean = float(np.mean(y_diffs))
    ydiff_max = float(np.max(y_diffs))

    # Foco en region boca: pares 21-28
    mouth_pair_indices = list(range(21, 29))
    mouth_mirror_mean = float(np.mean([mirror_errors[i] for i in mouth_pair_indices]))
    mouth_ydiff_mean = float(np.mean([y_diffs[i] for i in mouth_pair_indices]))

    # Lado estimado segun comisura mas baja.
    # En coordenadas de imagen normalizadas: y mayor = mas abajo.
    if abs(mouth_vertical_diff) < 0.045:
        estimated_side = "no_claro"
    elif mouth_vertical_diff > 0:
        estimated_side = "izquierda_imagen_mas_baja"
    else:
        estimated_side = "derecha_imagen_mas_baja"

    return {
        "mouth_vertical_abs": float(mouth_vertical_abs),
        "mouth_vertical_diff": float(mouth_vertical_diff),
        "mouth_slope_abs": float(mouth_slope_abs),
        "mouth_width": float(mouth_width),
        "mouth_center_x_abs": float(mouth_center_x_abs),
        "upper_lip_y_asym": float(upper_lip_y_asym),
        "lower_lip_y_asym": float(lower_lip_y_asym),
        "eye_aperture_diff": float(eye_aperture_diff),
        "brow_height_diff": float(brow_height_diff),
        "nose_x_abs": float(nose_x_abs),
        "chin_x_abs": float(chin_x_abs),
        "nose_chin_axis_diff": float(nose_chin_axis_diff),
        "mirror_mean": float(mirror_mean),
        "mirror_max": float(mirror_max),
        "ydiff_mean": float(ydiff_mean),
        "ydiff_max": float(ydiff_max),
        "mouth_mirror_mean": float(mouth_mirror_mean),
        "mouth_ydiff_mean": float(mouth_ydiff_mean),
        "estimated_side": estimated_side,
    }


def score_component(value: float, low: float, high: float) -> float:
    """
    Convierte una medicion en score 0..1.
    low = empieza a ser sospechoso.
    high = claramente alto.
    """
    if value <= low:
        return 0.0
    if value >= high:
        return 1.0
    return (value - low) / (high - low + 1e-6)


def compute_asymmetry_score(features: Dict[str, float], baseline: Optional[Dict[str, float]] = None) -> Dict[str, float]:
    """
    Score geometrico final.
    Si hay baseline, resta asimetria natural del usuario.
    """
    def val(name: str) -> float:
        x = float(features.get(name, 0.0))
        if baseline is not None and name in baseline:
            # Para valores absolutos se usa diferencia contra baseline.
            if name.endswith("_diff"):
                return x
            return abs(x - float(baseline.get(name, 0.0)))
        return x

    mouth_vertical = val("mouth_vertical_abs")
    mouth_slope = val("mouth_slope_abs")
    mouth_center = val("mouth_center_x_abs")
    upper_lip = val("upper_lip_y_asym")
    lower_lip = val("lower_lip_y_asym")
    eye_diff = val("eye_aperture_diff")
    brow_diff = val("brow_height_diff")
    axis_diff = val("nose_chin_axis_diff")
    mirror_mean = val("mirror_mean")
    ydiff_mean = val("ydiff_mean")
    mouth_mirror = val("mouth_mirror_mean")
    mouth_ydiff = val("mouth_ydiff_mean")

    # Umbrales empiricos iniciales.
    # Puedes ajustarlos con debug segun tu camara.
    s_mouth_vertical = score_component(mouth_vertical, 0.055, 0.160)
    s_mouth_slope = score_component(mouth_slope, 0.060, 0.180)
    s_mouth_center = score_component(mouth_center, 0.045, 0.140)
    s_upper_lip = score_component(upper_lip, 0.040, 0.120)
    s_lower_lip = score_component(lower_lip, 0.040, 0.120)
    s_eye = score_component(eye_diff, 0.055, 0.140)
    s_brow = score_component(brow_diff, 0.060, 0.160)
    s_axis = score_component(axis_diff, 0.045, 0.130)
    s_mirror = score_component(mirror_mean, 0.060, 0.150)
    s_ydiff = score_component(ydiff_mean, 0.045, 0.130)
    s_mouth_mirror = score_component(mouth_mirror, 0.060, 0.160)
    s_mouth_ydiff = score_component(mouth_ydiff, 0.045, 0.135)

    # Peso fuerte a boca/eje facial. Peso menor a ojos/cejas porque expresiones normales los alteran.
    score = (
        0.22 * s_mouth_vertical +
        0.16 * s_mouth_slope +
        0.12 * s_mouth_center +
        0.07 * s_upper_lip +
        0.07 * s_lower_lip +
        0.07 * s_axis +
        0.06 * s_mouth_mirror +
        0.08 * s_mouth_ydiff +
        0.05 * s_eye +
        0.04 * s_brow +
        0.03 * s_mirror +
        0.03 * s_ydiff
    )

    # Regla de seguridad: una sola feature no deberia disparar todo.
    # Si boca vertical y slope son muy bajos, limitamos el score.
    if s_mouth_vertical < 0.25 and s_mouth_slope < 0.25 and s_mouth_center < 0.25:
        score = min(score, 0.38)

    return {
        "score": safe_clip01(score),
        "s_mouth_vertical": safe_clip01(s_mouth_vertical),
        "s_mouth_slope": safe_clip01(s_mouth_slope),
        "s_mouth_center": safe_clip01(s_mouth_center),
        "s_upper_lip": safe_clip01(s_upper_lip),
        "s_lower_lip": safe_clip01(s_lower_lip),
        "s_eye": safe_clip01(s_eye),
        "s_brow": safe_clip01(s_brow),
        "s_axis": safe_clip01(s_axis),
        "s_mirror": safe_clip01(s_mirror),
        "s_ydiff": safe_clip01(s_ydiff),
        "s_mouth_mirror": safe_clip01(s_mouth_mirror),
        "s_mouth_ydiff": safe_clip01(s_mouth_ydiff),
    }


def decide_from_score(score: float, repeat_thr: float, positive_thr: float) -> Tuple[str, str, Tuple[int, int, int]]:
    if score >= positive_thr:
        return "FACE POSITIVO", "asimetria facial geometrica detectada", (0, 0, 255)

    if score >= repeat_thr:
        return "REPETIR", "asimetria intermedia / revisar postura", (0, 255, 255)

    return "FACE NEGATIVO", "sin caida facial significativa", (0, 200, 0)


# ============================================================
# OVALO Y POSTURA
# ============================================================

def pose_metrics(mp_points: np.ndarray) -> Dict[str, float]:
    xy = mp_points[:, :2]

    right_eye = xy[[33, 133, 159, 145]].mean(axis=0)
    left_eye = xy[[263, 362, 386, 374]].mean(axis=0)
    eye_vec = left_eye - right_eye

    interocular = float(np.linalg.norm(eye_vec)) + 1e-6
    roll_deg = float(math.degrees(math.atan2(float(eye_vec[1]), float(eye_vec[0]))))

    nose = xy[1]
    eye_center = (left_eye + right_eye) / 2.0
    nose_offset_norm = abs(float(nose[0] - eye_center[0])) / interocular

    mouth_width_norm = float(np.linalg.norm(xy[61] - xy[291])) / interocular
    cheek_z_norm = abs(float(mp_points[234, 2] - mp_points[454, 2])) / interocular

    left_cheek = xy[454]
    right_cheek = xy[234]
    d_left = float(np.linalg.norm(nose - left_cheek))
    d_right = float(np.linalg.norm(nose - right_cheek))
    cheek_ratio = min(d_left, d_right) / (max(d_left, d_right) + 1e-6)

    min_xy = xy.min(axis=0)
    max_xy = xy.max(axis=0)
    face_center = (min_xy + max_xy) / 2.0
    face_w = float(max_xy[0] - min_xy[0])
    face_h = float(max_xy[1] - min_xy[1])

    return {
        "interocular": interocular,
        "roll_deg": roll_deg,
        "nose_offset_norm": nose_offset_norm,
        "mouth_width_norm": mouth_width_norm,
        "cheek_z_norm": cheek_z_norm,
        "cheek_ratio": cheek_ratio,
        "face_center_x": float(face_center[0]),
        "face_center_y": float(face_center[1]),
        "face_w": face_w,
        "face_h": face_h,
    }


def oval_geometry(frame_shape) -> Dict[str, int]:
    h, w = frame_shape[:2]
    cx = int(w * 0.50)
    cy = int(h * 0.47)
    ax = int(w * 0.23)
    ay = int(h * 0.36)
    return {"cx": cx, "cy": cy, "ax": ax, "ay": ay}


def normalized_point_inside_oval(px: float, py: float, frame_shape) -> float:
    h, w = frame_shape[:2]
    g = oval_geometry(frame_shape)
    x = px * w
    y = py * h
    return ((x - g["cx"]) / max(1, g["ax"])) ** 2 + ((y - g["cy"]) / max(1, g["ay"])) ** 2


def oval_check(mp_points: np.ndarray, frame_shape, strict: bool = True) -> Tuple[bool, str, Dict[str, float]]:
    xy = mp_points[:, :2]
    pose = pose_metrics(mp_points)

    nose = xy[1]
    chin = xy[152]
    forehead = xy[10]
    left_cheek = xy[454]
    right_cheek = xy[234]
    left_eye = xy[[263, 362, 386, 374]].mean(axis=0)
    right_eye = xy[[33, 133, 159, 145]].mean(axis=0)
    mouth_center = (xy[61] + xy[291]) / 2.0

    points_to_check = {
        "nose": nose,
        "chin": chin,
        "forehead": forehead,
        "left_cheek": left_cheek,
        "right_cheek": right_cheek,
        "left_eye": left_eye,
        "right_eye": right_eye,
        "mouth_center": mouth_center,
        "face_center": np.array([pose["face_center_x"], pose["face_center_y"]], dtype=np.float32),
    }

    values = {
        name: float(normalized_point_inside_oval(float(p[0]), float(p[1]), frame_shape))
        for name, p in points_to_check.items()
    }

    core_thr = 0.92 if strict else 1.05
    face_center_thr = 0.28 if strict else 0.40

    if values["face_center"] > face_center_thr:
        return False, "CENTRE EL ROSTRO", values

    if values["nose"] > core_thr:
        return False, "CENTRE LA NARIZ", values

    if values["mouth_center"] > core_thr:
        return False, "CENTRE LA BOCA", values

    if values["left_eye"] > core_thr or values["right_eye"] > core_thr:
        return False, "CENTRE LOS OJOS", values

    border_thr = 1.35 if strict else 1.55
    for k in ["chin", "forehead", "left_cheek", "right_cheek"]:
        if values[k] > border_thr:
            return False, "ACOMODE EL ROSTRO EN EL OVALO", values

    return True, "OK", values


def pose_check(m: Dict[str, float], strict: bool = True) -> Tuple[bool, str]:
    roll_hard_limit = 16.0 if strict else 24.0
    nose_thr = 0.14 if strict else 0.20
    z_thr = 0.36 if strict else 0.50
    ratio_thr = 0.68 if strict else 0.58

    if m["interocular"] < 0.105:
        return False, "ACERQUESE"

    if m["interocular"] > 0.43:
        return False, "ALEJESE UN POCO"

    if m["mouth_width_norm"] < 0.45:
        return False, "BOCA POCO VISIBLE"

    if abs(m["roll_deg"]) > roll_hard_limit:
        return False, "ENDERECE LA CABEZA"

    if m["nose_offset_norm"] > nose_thr:
        return False, "MIRE DE FRENTE"

    if m["cheek_z_norm"] > z_thr:
        return False, "ROSTRO GIRADO"

    if m["cheek_ratio"] < ratio_thr:
        return False, "ROSTRO GIRADO"

    return True, "OK"


# ============================================================
# MEDIAPIPE
# ============================================================

def ensure_face_landmarker_model() -> Path:
    FACE_LANDMARKER_TASK.parent.mkdir(parents=True, exist_ok=True)

    if FACE_LANDMARKER_TASK.exists() and FACE_LANDMARKER_TASK.stat().st_size > 1024:
        return FACE_LANDMARKER_TASK

    print("[INFO] Descargando face_landmarker.task...")
    urllib.request.urlretrieve(FACE_LANDMARKER_URL, FACE_LANDMARKER_TASK)
    print(f"[OK] Descargado: {FACE_LANDMARKER_TASK}")
    return FACE_LANDMARKER_TASK


def create_face_landmarker():
    task_path = ensure_face_landmarker_model()
    base_options = python.BaseOptions(model_asset_path=str(task_path))
    options = vision.FaceLandmarkerOptions(
        base_options=base_options,
        running_mode=vision.RunningMode.VIDEO,
        num_faces=1,
        min_face_detection_confidence=0.60,
        min_face_presence_confidence=0.60,
        min_tracking_confidence=0.60,
        output_face_blendshapes=False,
        output_facial_transformation_matrixes=False,
    )
    return vision.FaceLandmarker.create_from_options(options)


def detect_mediapipe_points(detector, frame_bgr: np.ndarray, timestamp_ms: int) -> Optional[np.ndarray]:
    rgb = cv2.cvtColor(frame_bgr, cv2.COLOR_BGR2RGB)
    rgb = np.ascontiguousarray(rgb)
    mp_image = mp.Image(image_format=mp.ImageFormat.SRGB, data=rgb)
    result = detector.detect_for_video(mp_image, timestamp_ms)

    if not result.face_landmarks:
        return None

    pts = np.array([[lm.x, lm.y, lm.z] for lm in result.face_landmarks[0]], dtype=np.float32)

    if pts.shape[0] < 468:
        return None

    return pts


# ============================================================
# CAMARA
# ============================================================

def try_open_camera(index: int, width: int, height: int):
    for backend_name, backend in CAMERA_BACKENDS:
        cap = cv2.VideoCapture(index, backend)

        if not cap.isOpened():
            cap.release()
            continue

        cap.set(cv2.CAP_PROP_FRAME_WIDTH, width)
        cap.set(cv2.CAP_PROP_FRAME_HEIGHT, height)

        ok, frame = cap.read()
        if ok and frame is not None:
            print(f"[OK] Camara abierta: index={index} backend={backend_name}")
            return cap

        cap.release()

    return None


def open_camera(index: int, width: int, height: int):
    if index >= 0:
        cap = try_open_camera(index, width, height)
        if cap is not None:
            return cap
        raise RuntimeError(f"No pude abrir camara {index}. Prueba con --camera -1")

    print("[INFO] Buscando camara...")
    for i in range(8):
        cap = try_open_camera(i, width, height)
        if cap is not None:
            return cap

    raise RuntimeError("No se encontro camara disponible.")


# ============================================================
# UI
# ============================================================

def draw_oval(frame, status_ok: bool, message: str):
    g = oval_geometry(frame.shape)
    color = (0, 220, 0) if status_ok else (0, 255, 255)
    thickness = 3 if status_ok else 2

    cv2.ellipse(
        frame,
        (g["cx"], g["cy"]),
        (g["ax"], g["ay"]),
        0,
        0,
        360,
        color,
        thickness,
        cv2.LINE_AA,
    )

    eye_y = int(g["cy"] - g["ay"] * 0.22)
    cv2.line(
        frame,
        (int(g["cx"] - g["ax"] * 0.55), eye_y),
        (int(g["cx"] + g["ax"] * 0.55), eye_y),
        color,
        1,
        cv2.LINE_AA,
    )

    cv2.circle(frame, (g["cx"], g["cy"]), 4, color, -1)

    cv2.putText(
        frame,
        message,
        (30, 38),
        cv2.FONT_HERSHEY_SIMPLEX,
        0.72,
        color,
        2,
        cv2.LINE_AA,
    )


def draw_bar(frame, label: str, value: float, x: int, y: int, color):
    value = safe_clip01(value)
    width = 340
    height = 24

    cv2.putText(
        frame,
        f"{label}: {value * 100:5.1f}%",
        (x, y - 8),
        cv2.FONT_HERSHEY_SIMPLEX,
        0.62,
        color,
        2,
        cv2.LINE_AA,
    )
    cv2.rectangle(frame, (x, y), (x + width, y + height), (90, 90, 90), 1)
    cv2.rectangle(frame, (x, y), (x + int(width * value), y + height), color, -1)


def draw_lines(frame, lines: List[str], x: int, y: int, color=(230, 230, 230), scale=0.50, thickness=1):
    for i, line in enumerate(lines):
        cv2.putText(
            frame,
            str(line),
            (x, y + i * 22),
            cv2.FONT_HERSHEY_SIMPLEX,
            scale,
            color,
            thickness,
            cv2.LINE_AA,
        )


# ============================================================
# MAIN
# ============================================================

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--camera", type=int, default=-1)
    parser.add_argument("--width", type=int, default=960)
    parser.add_argument("--height", type=int, default=540)
    parser.add_argument("--smooth", type=int, default=12)
    parser.add_argument("--repeat-thr", type=float, default=0.35)
    parser.add_argument("--positive-thr", type=float, default=0.58)
    parser.add_argument("--mirror", action="store_true")
    parser.add_argument("--loose-pose", action="store_true")
    args = parser.parse_args()

    strict_pose = not args.loose_pose

    cap = open_camera(args.camera, args.width, args.height)
    detector = create_face_landmarker()

    score_hist = deque(maxlen=max(1, args.smooth))
    fps_hist = deque(maxlen=20)
    debug = False

    baseline: Optional[Dict[str, float]] = None
    baseline_collecting = False
    baseline_start = 0.0
    baseline_samples: List[Dict[str, float]] = []

    last_time = time.time()
    start_ms = int(time.time() * 1000)

    print("[OK] Geometric tester iniciado.")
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
            geom = {}
            score_parts = {}
            final_score = 0.0

            if mp_points is not None:
                pose = pose_metrics(mp_points)
                oval_ok, oval_msg, oval_values = oval_check(mp_points, frame.shape, strict=strict_pose)
                pose_ok, pose_msg = pose_check(pose, strict=strict_pose)

                if not oval_ok:
                    quality_msg = oval_msg
                    score_hist.clear()
                elif not pose_ok:
                    quality_msg = pose_msg
                    score_hist.clear()
                else:
                    quality_msg = "Capturando rostro correctamente"
                    lm68 = mediapipe_to_lm68(mp_points)
                    geom = compute_geometry_features(lm68)

                    if baseline_collecting:
                        baseline_samples.append(geom)

                    score_parts = compute_asymmetry_score(geom, baseline=baseline)
                    score_hist.append(score_parts["score"])

                    if len(score_hist) >= max(3, args.smooth // 2):
                        final_score = float(np.mean(score_hist))
                        valid = True
                    else:
                        quality_msg = f"Estabilizando captura {len(score_hist)}/{max(3, args.smooth // 2)}"

            else:
                score_hist.clear()

            # Baseline opcional: 2 segundos de rostro normal.
            if baseline_collecting and (now - baseline_start >= 2.0):
                baseline_collecting = False

                if len(baseline_samples) >= 8:
                    keys = [k for k, v in baseline_samples[0].items() if isinstance(v, (int, float))]
                    baseline = {
                        k: float(np.median([sample[k] for sample in baseline_samples]))
                        for k in keys
                    }
                    score_hist.clear()
                    print("[OK] Baseline calibrado con rostro neutro.")
                else:
                    print("[WARN] Baseline fallido: pocas muestras validas.")

                baseline_samples = []

            draw_oval(display, oval_ok and pose_ok, quality_msg)

            if baseline_collecting:
                remaining = max(0.0, 2.0 - (now - baseline_start))
                cv2.rectangle(display, (20, 48), (display.shape[1] - 20, 82), (0, 0, 0), -1)
                cv2.putText(
                    display,
                    f"CALIBRANDO BASELINE NEUTRO... {remaining:.1f}s",
                    (30, 72),
                    cv2.FONT_HERSHEY_SIMPLEX,
                    0.65,
                    (0, 255, 255),
                    2,
                    cv2.LINE_AA,
                )

            if valid:
                title, msg, color = decide_from_score(
                    final_score,
                    repeat_thr=args.repeat_thr,
                    positive_thr=args.positive_thr,
                )

                draw_bar(display, "Asimetria geometrica", final_score, 30, 88, (0, 0, 255) if final_score >= args.positive_thr else (0, 165, 255))

                cv2.putText(display, title, (30, 160),
                            cv2.FONT_HERSHEY_SIMPLEX, 0.95, color, 2, cv2.LINE_AA)
                cv2.putText(display, msg, (30, 195),
                            cv2.FONT_HERSHEY_SIMPLEX, 0.58, color, 1, cv2.LINE_AA)

                side_text = geom.get("estimated_side", "no_claro")
                baseline_text = "SI" if baseline is not None else "NO"

                lines = [
                    f"Lado estimado: {side_text}",
                    f"Baseline: {baseline_text} | repeat >= {args.repeat_thr:.2f} | positivo >= {args.positive_thr:.2f}",
                    f"Frames promedio: {len(score_hist)}/{args.smooth}",
                    "Metodo geometrico, sin IA. Prototipo FAST Face.",
                ]

                if debug:
                    lines += [
                        f"mouth_v={geom.get('mouth_vertical_abs',0):.3f} slope={geom.get('mouth_slope_abs',0):.3f} "
                        f"mouth_x={geom.get('mouth_center_x_abs',0):.3f}",
                        f"eye={geom.get('eye_aperture_diff',0):.3f} brow={geom.get('brow_height_diff',0):.3f} axis={geom.get('nose_chin_axis_diff',0):.3f}",
                        f"mirror={geom.get('mirror_mean',0):.3f} ydiff={geom.get('ydiff_mean',0):.3f} "
                        f"mouth_mirror={geom.get('mouth_mirror_mean',0):.3f}",
                        f"scores: mouth_v={score_parts.get('s_mouth_vertical',0):.2f} slope={score_parts.get('s_mouth_slope',0):.2f} "
                        f"mouth_x={score_parts.get('s_mouth_center',0):.2f} axis={score_parts.get('s_axis',0):.2f}",
                        f"pose roll={pose.get('roll_deg',0):.2f} nose={pose.get('nose_offset_norm',0):.3f} "
                        f"z={pose.get('cheek_z_norm',0):.3f} ratio={pose.get('cheek_ratio',0):.3f}",
                        f"oval nose={oval_values.get('nose',0):.2f} face_center={oval_values.get('face_center',0):.2f} "
                        f"mouth={oval_values.get('mouth_center',0):.2f}",
                    ]

                draw_lines(display, lines, 30, 230)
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

            cv2.imshow("ACV Face Geometric Live + Ovalo", display)

            key = cv2.waitKey(1) & 0xFF
            if key in (ord("q"), ord("Q")):
                break

            if key in (ord("d"), ord("D")):
                debug = not debug
                print(f"[INFO] Debug = {debug}")

            if key in (ord("r"), ord("R")):
                score_hist.clear()
                baseline = None
                baseline_collecting = False
                baseline_samples = []
                print("[INFO] Reset: promedio y baseline eliminados.")

            if key in (ord("b"), ord("B")):
                baseline_collecting = True
                baseline_start = time.time()
                baseline_samples = []
                score_hist.clear()
                print("[INFO] Baseline iniciado: mantenga rostro neutro 2 segundos.")

    cap.release()
    cv2.destroyAllWindows()


if __name__ == "__main__":
    main()
