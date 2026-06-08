# ACV Test App

Aplicación Flutter para screening FAST (Face, Arm, Speech).

## Modelo facial activo

El módulo Face usa únicamente:

- `artifacts/palsy_facemesh_mobile.tflite`
- `artifacts/feature_spec.json`

Pipeline móvil:

1. Captura de imagen.
2. FaceMesh (ML Kit) para landmarks.
3. Construcción de features geométricas.
4. Normalización con `mean/std` de `feature_spec.json`.
5. Inferencia TFLite.
6. Score vs threshold (`classifier_threshold_mobile` / fallback `classifier_threshold`).

## Assets requeridos en pubspec

```yaml
flutter:
  assets:
    - assets/i18n/
    - assets/config/
    - artifacts/
```

## Configuración

`assets/config/app_config.json` debe apuntar a:

- `modelAssetPath: artifacts/palsy_facemesh_mobile.tflite`
- `featureSpecAssetPath: artifacts/feature_spec.json`

## Preparar y ejecutar en Android (Windows)

Este repositorio conserva código Android personalizado para SMS y sensores. Si la copia local se descargó antes de que se generara la estructura Android completa, Flutter puede mostrar:

```text
Build failed due to use of deleted Android v1 embedding.
```

`MainActivity` ya utiliza el embedding Android v2. Flutter usa la presencia de `android/build.gradle` para localizar `android/app/src/main/AndroidManifest.xml`. Si falta el archivo Gradle raíz, busca el manifiesto en una ruta antigua, no encuentra el metadato v2 y muestra ese mensaje aunque `MainActivity` sea correcta.

### 1. Requisitos

Instala lo siguiente:

- Flutter estable.
- Android Studio con Android SDK, Platform Tools y un emulador, o un teléfono Android físico.
- En Android Studio, usa el JDK incluido. Flutter normalmente lo detecta automáticamente.

Verifica la instalación desde PowerShell:

```powershell
flutter doctor -v
flutter doctor --android-licenses
```

Acepta todas las licencias que solicite el segundo comando. Corrige los errores marcados por `flutter doctor` antes de continuar.

### 2. Actualizar y verificar la estructura Android

Desde la raíz del repositorio ejecuta:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\tool\bootstrap_android.ps1
```

El script verifica que estén presentes `android/build.gradle`, `android/settings.gradle`, el Gradle wrapper, el manifiesto y `MainActivity`. También confirma el embedding v2, elimina artefactos antiguos y ejecuta `flutter pub get`.

También puedes hacerlo manualmente después de actualizar el repositorio:

```powershell
git pull
Test-Path .\android\build.gradle
flutter clean
flutter pub get
flutter run -d RFCY10G8PCM
```

`Test-Path` debe responder `True`. Si responde `False`, todavía no tienes el commit que agrega la estructura Android correcta.

### 3. Iniciar un dispositivo

Para un teléfono físico:

1. Activa las opciones de desarrollador y la depuración USB.
2. Conecta el teléfono y acepta la autorización de depuración.
3. Verifica que Flutter lo detecte:

```powershell
flutter devices
```

Para un emulador, ábrelo desde Android Studio en **Device Manager** y vuelve a ejecutar `flutter devices`.

### 4. Ejecutar la aplicación

```powershell
flutter run
```

Si hay varios dispositivos:

```powershell
flutter devices
flutter run -d ID_DEL_DISPOSITIVO
```

### 5. Si todavía aparece el error del embedding

Confirma que PowerShell esté ubicado en la carpeta que contiene `pubspec.yaml` y ejecuta:

```powershell
flutter clean
Remove-Item -Recurse -Force .dart_tool, build, android\.gradle, android\app\.gradle -ErrorAction SilentlyContinue
flutter pub get
flutter run -v
```

La actividad Android válida debe importar:

```kotlin
import io.flutter.embedding.android.FlutterActivity
```

No debe existir ninguna referencia a `io.flutter.app.FlutterActivity`, `io.flutter.app.FlutterApplication` o `PluginRegistry.Registrar`.
