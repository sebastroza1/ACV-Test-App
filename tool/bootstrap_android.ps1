$ErrorActionPreference = "Stop"

function Assert-Command($Name) {
    if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
        throw "No se encontró '$Name' en PATH. Instala Flutter y reinicia PowerShell."
    }
}

Assert-Command "flutter"

$projectRoot = Split-Path -Parent $PSScriptRoot
Set-Location $projectRoot

Write-Host "==> Verificando Flutter" -ForegroundColor Cyan
flutter --version

Write-Host "==> Verificando la estructura Android embedding v2" -ForegroundColor Cyan

$requiredFiles = @(
    "android/build.gradle",
    "android/settings.gradle",
    "android/gradle/wrapper/gradle-wrapper.properties",
    "android/app/src/main/AndroidManifest.xml",
    "android/app/src/main/kotlin/com/example/acv_test_app/MainActivity.kt"
)

$missingFiles = @($requiredFiles | Where-Object { -not (Test-Path $_) })
if ($missingFiles.Count -gt 0) {
    throw "Faltan estos archivos Android: $($missingFiles -join ', '). Ejecuta 'flutter create --platforms=android --org com.example .' manualmente y revisa la salida."
}

$mainActivity = Get-Content "android/app/src/main/kotlin/com/example/acv_test_app/MainActivity.kt" -Raw
if ($mainActivity -notmatch "io\.flutter\.embedding\.android\.FlutterActivity") {
    throw "MainActivity no usa el embedding Android v2 de Flutter. No continúes hasta corregirlo."
}

[xml]$manifest = Get-Content "android/app/src/main/AndroidManifest.xml"
$androidNamespace = "http://schemas.android.com/apk/res/android"
$namespaceManager = New-Object System.Xml.XmlNamespaceManager($manifest.NameTable)
$namespaceManager.AddNamespace("android", $androidNamespace)
$embeddingNode = $manifest.SelectSingleNode("//meta-data[@android:name='flutterEmbedding' and @android:value='2']", $namespaceManager)
if ($null -eq $embeddingNode) {
    throw "AndroidManifest.xml no declara flutterEmbedding con valor 2."
}

Write-Host "==> Limpiando artefactos antiguos" -ForegroundColor Cyan
flutter clean

Write-Host "==> Descargando dependencias" -ForegroundColor Cyan
flutter pub get

Write-Host ""
Write-Host "Android quedó preparado." -ForegroundColor Green
Write-Host "Conecta un teléfono o inicia un emulador y ejecuta:" -ForegroundColor Green
Write-Host "  flutter devices"
Write-Host "  flutter run"
