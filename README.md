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

`MainActivity` ya utiliza el embedding Android v2. El mensaje aparece cuando faltan archivos generados de la plataforma Android o quedaron artefactos de una versión anterior de Flutter.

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

### 2. Generar los archivos Android faltantes

Desde la raíz del repositorio ejecuta:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\tool\bootstrap_android.ps1
```

El script ejecuta `flutter create --platforms=android --org com.example .` **sin `--overwrite`**, por lo que completa la plataforma Android sin reemplazar los archivos existentes de la aplicación. Después elimina artefactos antiguos y ejecuta `flutter pub get`.

También puedes hacerlo manualmente:

```powershell
flutter create --platforms=android --org com.example .
flutter clean
flutter pub get
```

No uses `flutter create --overwrite`, porque podría reemplazar archivos personalizados del proyecto.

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
