#!/usr/bin/env python3
"""Checks the files Flutter uses to classify the Android embedding version."""

from pathlib import Path
import sys
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
ANDROID = ROOT / "android"
ROOT_GRADLE = ANDROID / "build.gradle"
APP_MANIFEST = ANDROID / "app" / "src" / "main" / "AndroidManifest.xml"
DEBUG_MANIFEST = ANDROID / "app" / "src" / "debug" / "AndroidManifest.xml"
PROFILE_MANIFEST = ANDROID / "app" / "src" / "profile" / "AndroidManifest.xml"
ANDROID_NS = "{http://schemas.android.com/apk/res/android}"

errors: list[str] = []
if not ROOT_GRADLE.is_file():
    errors.append(
        "Falta android/build.gradle. Sin él, Flutter busca android/AndroidManifest.xml "
        "y clasifica el proyecto como embedding v1."
    )
if not APP_MANIFEST.is_file():
    errors.append(f"Falta {APP_MANIFEST.relative_to(ROOT)}.")
else:
    document = ET.parse(APP_MANIFEST)
    applications = document.getroot().findall("application")
    if any(app.get(f"{ANDROID_NS}name") == "io.flutter.app.FlutterApplication" for app in applications):
        errors.append("AndroidManifest.xml usa io.flutter.app.FlutterApplication (embedding v1).")

    metadata = document.getroot().iter("meta-data")
    embedding_values = [
        item.get(f"{ANDROID_NS}value")
        for item in metadata
        if item.get(f"{ANDROID_NS}name") == "flutterEmbedding"
    ]
    if "2" not in embedding_values:
        errors.append('Falta <meta-data android:name="flutterEmbedding" android:value="2"/>.')

for manifest_path in (DEBUG_MANIFEST, PROFILE_MANIFEST):
    if not manifest_path.is_file():
        errors.append(f"Falta {manifest_path.relative_to(ROOT)} para el servicio de desarrollo de Flutter.")
        continue
    manifest = ET.parse(manifest_path)
    permissions = {
        item.get(f"{ANDROID_NS}name")
        for item in manifest.getroot().findall("uses-permission")
    }
    if "android.permission.INTERNET" not in permissions:
        errors.append(f"{manifest_path.relative_to(ROOT)} no declara android.permission.INTERNET.")

if errors:
    print("Android embedding check failed:", file=sys.stderr)
    for error in errors:
        print(f"- {error}", file=sys.stderr)
    raise SystemExit(1)

print("Android embedding v2 structure is valid.")
