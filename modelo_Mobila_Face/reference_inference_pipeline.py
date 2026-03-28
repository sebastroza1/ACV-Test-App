import json
from pathlib import Path

import cv2
import mediapipe as mp
import numpy as np
import tensorflow as tf

SPEC_PATH = Path("feature_spec.json")
MODEL_PATH = Path("palsy_facemesh_mlp_float32.tflite")


def load_spec():
    spec = json.loads(SPEC_PATH.read_text(encoding="utf-8"))
    mean = np.array(spec["mean"], dtype=np.float32)
    std = np.array(spec["std"], dtype=np.float32)
    img_size = int(spec.get("img_size", 256))
    thr = float(spec.get("classifier_threshold", 0.5))
    return spec, mean, std, img_size, thr


def apply_clahe(bgr_face):
    gray = cv2.cvtColor(bgr_face, cv2.COLOR_BGR2GRAY)
    clahe = cv2.createCLAHE(clipLimit=2.0, tileGridSize=(8, 8))
    g2 = clahe.apply(gray)
    return cv2.cvtColor(g2, cv2.COLOR_GRAY2BGR)


def detect_face_haar(bgr, cascade):
    gray = cv2.cvtColor(bgr, cv2.COLOR_BGR2GRAY)
    faces = cascade.detectMultiScale(gray, 1.1, 5, minSize=(60, 60))
    if len(faces) == 0:
        return None
    return max(faces, key=lambda f: f[2] * f[3])


def crop_square_with_padding(bgr, bbox, pad_ratio=0.40):
    h_img, w_img = bgr.shape[:2]
    x, y, w, h = bbox
    cx = x + w / 2.0
    cy = y + h / 2.0
    side = max(w, h) * (1.0 + pad_ratio)
    x1 = int(cx - side / 2)
    y1 = int(cy - side / 2)
    x2 = int(cx + side / 2)
    y2 = int(cy + side / 2)
    x1c = max(0, x1)
    y1c = max(0, y1)
    x2c = min(w_img - 1, x2)
    y2c = min(h_img - 1, y2)
    face = bgr[y1c:y2c, x1c:x2c]
    if face.size == 0:
        return None
    return face


def extract_facemesh_468(face_bgr, face_mesh, img_size):
    h, w = face_bgr.shape[:2]
    s = min(h, w)
    y0 = (h - s) // 2
    x0 = (w - s) // 2
    face_sq = face_bgr[y0:y0+s, x0:x0+s]
    face_sq = apply_clahe(face_sq)
    face_rgb = cv2.cvtColor(face_sq, cv2.COLOR_BGR2RGB)
    face_rgb = cv2.resize(face_rgb, (img_size, img_size), interpolation=cv2.INTER_AREA)
    res = face_mesh.process(face_rgb)
    if not res.multi_face_landmarks:
        return None
    lm = res.multi_face_landmarks[0].landmark
    if len(lm) != 468:
        return None
    vec = np.empty((468, 3), dtype=np.float32)
    for i, p in enumerate(lm):
        vec[i] = (p.x, p.y, p.z)
    return vec.flatten()


def load_interpreter():
    interpreter = tf.lite.Interpreter(model_path=str(MODEL_PATH))
    interpreter.allocate_tensors()
    input_details = interpreter.get_input_details()[0]
    output_details = interpreter.get_output_details()[0]
    return interpreter, input_details, output_details


def predict_frame(frame_bgr):
    spec, mean, std, img_size, thr = load_spec()
    cascade = cv2.CascadeClassifier(cv2.data.haarcascades + "haarcascade_frontalface_default.xml")
    bbox = detect_face_haar(frame_bgr, cascade)
    if bbox is None:
        return {"ok": False, "reason": "no_face"}
    face = crop_square_with_padding(frame_bgr, bbox, pad_ratio=0.40)
    if face is None:
        return {"ok": False, "reason": "bad_crop"}
    with mp.solutions.face_mesh.FaceMesh(
        static_image_mode=True,
        max_num_faces=1,
        refine_landmarks=False,
        min_detection_confidence=0.05,
        min_tracking_confidence=0.05,
    ) as fm:
        vec = extract_facemesh_468(face, fm, img_size)
    if vec is None or vec.shape[0] != mean.shape[0]:
        return {"ok": False, "reason": "no_mesh"}
    x = ((vec - mean) / std).astype(np.float32)[None, :]
    interpreter, input_details, output_details = load_interpreter()
    interpreter.set_tensor(input_details["index"], x)
    interpreter.invoke()
    prob = float(interpreter.get_tensor(output_details["index"])[0][0])
    label = "palsy" if prob >= thr else "normal"
    return {"ok": True, "prob": prob, "label": label, "threshold": thr}
