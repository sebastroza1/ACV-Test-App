param(
    [string]$DeviceId = "RFCY10G8PCM"
)

$ErrorActionPreference = "Stop"

function Assert-Command($Name) {
    if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
        throw "No se encontró '$Name' en PATH."
    }
}

Assert-Command "flutter"

$adbCommand = Get-Command "adb" -ErrorAction SilentlyContinue
if ($adbCommand) {
    $adb = $adbCommand.Source
} else {
    $adbCandidates = @(
        $(if ($env:ANDROID_HOME) { Join-Path $env:ANDROID_HOME "platform-tools/adb.exe" }),
        $(if ($env:ANDROID_SDK_ROOT) { Join-Path $env:ANDROID_SDK_ROOT "platform-tools/adb.exe" }),
        $(if ($env:LOCALAPPDATA) { Join-Path $env:LOCALAPPDATA "Android/Sdk/platform-tools/adb.exe" })
    ) | Where-Object { $_ -and (Test-Path $_) }
    if ($adbCandidates.Count -eq 0) {
        throw "No se encontró adb. Instala Android SDK Platform Tools o agrega platform-tools a PATH."
    }
    $adb = $adbCandidates[0]
}

$projectRoot = Split-Path -Parent $PSScriptRoot
Set-Location $projectRoot

Write-Host "==> Verificando dispositivo $DeviceId" -ForegroundColor Cyan
$deviceState = (& $adb -s $DeviceId get-state 2>$null).Trim()
if ($deviceState -ne "device") {
    throw "El dispositivo '$DeviceId' no está disponible. Ejecuta 'flutter devices' y pasa el identificador correcto con -DeviceId."
}

Write-Host "==> Limpiando logcat" -ForegroundColor Cyan
& $adb -s $DeviceId logcat -c

Write-Host "==> Ejecutando la aplicación" -ForegroundColor Cyan
Write-Host "Si Flutter pierde la conexión, espera a que finalice y este script guardará logcat." -ForegroundColor Yellow
flutter run -d $DeviceId -v
$flutterExitCode = $LASTEXITCODE

$logPath = Join-Path $projectRoot "android-run-logcat.txt"
Write-Host "==> Guardando diagnóstico en $logPath" -ForegroundColor Cyan
& $adb -s $DeviceId logcat -d -v time | Out-File -FilePath $logPath -Encoding utf8

$importantLines = Select-String -Path $logPath -Pattern "FATAL EXCEPTION|AndroidRuntime|E/flutter|acv_test_app|Process: com.example.acv_test_app" -Context 2,8
if ($importantLines) {
    Write-Host "==> Líneas relevantes de logcat" -ForegroundColor Yellow
    $importantLines | ForEach-Object { $_.ToString() }
} else {
    Write-Host "No se encontraron errores fatales evidentes. Revisa el archivo completo: $logPath" -ForegroundColor Yellow
}

exit $flutterExitCode
