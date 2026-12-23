# StockFlow Frontend (Flutter)

[← Back to root README](../README.md)

Cross-platform Flutter client for the StockFlow API, supporting web, Android, iOS, and desktop with JWT login, `ADMIN`/`USER` role routing, stock movements, barcode lookup, and product photo uploads.

## Setup

Requirements: **Flutter SDK** (Dart 3.14+, see `pubspec.yaml`) and the backend running on port `3001`.

```bash
cd frontend
flutter pub get
```

## Running

### All at once (recommended)

From the repository root, run `./run_all.sh`. It starts the backend, waits for `http://localhost:3001/health`, and opens the Flutter web app at **http://127.0.0.1:8080**.

### Web only

```bash
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8080
```

Then open `http://127.0.0.1:8080` in your browser. To use a different Flutter web renderer/device, see `flutter devices`.

### Phone / emulator

Connect a device or start an emulator, then run:

```bash
flutter run
```

On a **physical phone**, `localhost` points to the phone itself, not your computer. Update the base URL as described below before running.

## API base URL

`frontend/lib/api_service.dart` defines:

```dart
static const String defaultBaseUrl = 'http://localhost:3001';
```

- **Web / emulator on the same machine:** keep `http://localhost:3001`.
- **Physical phone:** replace `localhost` with your computer's LAN IP, e.g. `http://192.168.1.10:3001`, and make sure the phone is on the same Wi-Fi network. You may also need to set `CORS_ORIGIN` in `backend/.env` to allow the frontend origin.

Restart (hot restart) the app after changing `defaultBaseUrl`. Backend setup and the full endpoint list are in [backend/README.md](../backend/README.md).

## Verification

```bash
flutter analyze
flutter test
flutter build web --release
```
