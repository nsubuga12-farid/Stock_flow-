# StockFlow Frontend

[← Back to root README](../README.md)

Cross-platform Flutter client for the StockFlow API, supporting web, Android, iOS, and desktop with JWT login, `ADMIN`/`USER` role routing, stock movements, barcode lookup, and product photo uploads.

## Setup

Requirements: Flutter SDK with Dart 3.14+ as specified in `pubspec.yaml`, and the backend running on port 3001.

```bash
cd frontend
flutter pub get
```

## Running

### All at once

From the repository root:

- Linux and macOS: `./run_all.sh`
- Windows: `run_all.bat`

The launcher starts the backend, waits for `http://localhost:3001/health`, and serves the Flutter web app at http://127.0.0.1:8080.

### Web only

```bash
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8080
```

Then open http://127.0.0.1:8080 in your browser. Run `flutter devices` to list available targets.

### Phone or emulator

Connect a device or start an emulator, then run:

```bash
flutter run
```

On a physical phone, `localhost` refers to the phone itself. Update the base URL as described below before running.

## API base URL

`frontend/lib/api_service.dart` defines:

```dart
static const String defaultBaseUrl = 'http://localhost:3001';
```

- Web and emulator on the same machine: keep `http://localhost:3001`.
- Physical phone: replace `localhost` with your computer's LAN IP, for example `http://192.168.1.10:3001`, and connect the phone to the same Wi-Fi network. Add the frontend origin to `CORS_ORIGIN` in `backend/.env` if required.

Hot restart the app after changing `defaultBaseUrl`. Backend setup and the full endpoint list are in [backend/README.md](../backend/README.md).

## Verification

```bash
flutter analyze
flutter test
flutter build web --release
```
