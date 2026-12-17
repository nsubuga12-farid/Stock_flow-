# StockFlow

A Flutter client for the Stock Inventory API with JWT login, `ADMIN`/`USER`
role routing, live stock movements, barcode lookup and product photo uploads.

## Running

```bash
flutter pub get
flutter run
```

The app talks to `http://localhost:3000` by default. To point it at another
backend, build with a dart define:

```bash
flutter run --dart-define=STOCKFLOW_API_URL=http://localhost:3001
```

## Signing in

Demo accounts (seeded by the API):

| Role  | Email               | Password       |
|-------|---------------------|----------------|
| ADMIN | admin@example.com   | Admin123!      |
| USER  | demo@example.com    | Password123!   |

`USER` accounts get the Home / Stock / Scan / Alerts / Insights tabs and can
record stock in, stock out and adjustments. `ADMIN` accounts additionally get a
control-centre home, a Users tab and product management (add, photo upload,
delete, stock management).

The JWT payload is decoded on the client for claims, while the authoritative
role is read from the API's auth response (`/api/auth/login`, `/api/auth/me`)
because the backend resolves roles from the database on every request.

## Verification

```bash
flutter analyze
flutter test
flutter build web --release
```
