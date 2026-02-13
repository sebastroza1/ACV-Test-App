# ACV-Test-App

Aplicación móvil Flutter (Android + iOS) para cribado preventivo de ACV basada en protocolo FAST.

## Setup
1. Instalar Flutter SDK estable.
2. Ejecutar:
   ```bash
   flutter pub get
   flutter run
   ```
3. Verificar assets de configuración en `assets/config/app_config.json`.

## Arquitectura
- **Clean Architecture + MVVM con BLoC**:
  - `presentation/`: UI, páginas y BLoC (`flutter_bloc`).
  - `domain/`: entidades, repositorios abstractos, casos de uso y `ScoreEngine`.
  - `data/`: datasource local/mock y repositorios concretos.
- **DI** con `get_it` en `lib/core/di/injection_container.dart`.
- **Errores** con `Result<Either<Failure,T>>` para evitar propagar excepciones a UI.
- **Persistencia**:
  - Hive para perfil/historial.
  - SharedPreferences para flags simples (idioma).
- **i18n** centralizado en `lib/core/i18n/app_localizations.dart`.

## Modo mock (emulador)
- Speech: `SpeechDataSourceMock` usa `speech_to_text` inicializado y retorna métricas simuladas.
- Face: `FaceDataSourceMock` simula landmarks y asimetría.
- Arm: `ArmDataSourceMock` simula sensores inerciales y puente wearable.

## Flujo FAST secuencial
`Speech -> Face -> Arm -> Result` usando rutas del `AppRouter`.

## Notas
- El consentimiento del perfil clínico es obligatorio para usar la app.
- Todos los textos de UI están centralizados en i18n para permitir cambio de idioma.
