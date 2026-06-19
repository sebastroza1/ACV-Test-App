# Configuración Huawei Health para ACV-Test-App

Package oficial de la app Android:

```text
com.sebastroza.tesis
```

## SHA-256 usado por `flutter run`

Para pruebas con `flutter run` se usa la firma **debug** generada en el computador de desarrollo. Ese SHA-256 debug debe estar registrado en AppGallery Connect para la app `com.sebastroza.tesis`.

Desde macOS/Linux:

```bash
cd android
./gradlew signingReport
```

Desde Windows PowerShell:

```powershell
cd C:\Users\sebas\StudioProjects\ACV-Test-App\android
.\gradlew signingReport
```

En la salida del comando busca el bloque:

```text
Variant: debug
Config: debug
SHA-256: XX:XX:XX:...
```

Ese valor `SHA-256` es el que debe agregarse en AppGallery Connect para `com.sebastroza.tesis` mientras se prueba con `flutter run`.

## Después de agregar el SHA-256 debug

1. Descargar nuevamente `agconnect-services.json` desde AppGallery Connect.
2. Reemplazar el archivo local en:

   ```text
   android/app/agconnect-services.json
   ```

3. Desinstalar la app del celular para evitar configuraciones antiguas:

   ```bash
   adb uninstall com.sebastroza.tesis
   ```

4. Ejecutar nuevamente:

   ```bash
   flutter clean
   flutter pub get
   flutter run
   ```

## Firma release

Para publicación final se debe generar una firma release y agregar también su SHA-256 en AppGallery Connect, pero para `flutter run` se usa debug.

No subas al repositorio archivos `.jks`, `.keystore`, contraseñas ni claves privadas.
