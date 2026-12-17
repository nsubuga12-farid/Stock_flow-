# STOCK_FLOW PROJECT REPORT

**Document type:** Engineering & Systems Report
**Scope:** `stockflow_app` (Flutter client) and `my-project/task-api` (Node.js/Express backend)
**Prepared for:** Product, Engineering, QA and Accessibility teams
**Status:** Phase 1 HCI/accessibility upgrade and WebAuthn security integration — complete; production hardening in progress

---

## 1. Executive Summary

StockFlow is an inventory management system organised around three user-facing capabilities — **Scan**, **Sync** and **Alert**:

- **Scan:** look up products by SKU or barcode through the backend (`GET /api/products/scan/:barcode`), with a manual-entry fallback until a live camera scanner package is connected.
- **Sync:** keep the client's inventory state aligned with the server through paginated, timestamped refresh (`/api/products`, `/api/movements`), with an explicit "last synced" indicator rather than fabricated counters.
- **Alert:** surface out-of-stock and low-stock products in a dedicated alerts centre, with reorder levels and real-time status driven by controller state.

The goal of the recent upgrade was to transform StockFlow into a **WCAG 2.2 AA-compliant, high-end, secure system**. On the frontend this meant a Phase 1 HCI audit and a shared, accessible design system; on the backend it meant the addition of **WebAuthn passkey authentication** with single-use, challenge-based verification, enabling **biometric** (Face ID / fingerprint) and **voice**-assisted interaction on top of conventional password login.

The work is split across two repositories:

| Component | Directory | Role |
| --- | --- | --- |
| Client application | `stockflow_app/` | Flutter/Dart UI, design system, biometrics and voice assistant |
| REST API | `my-project/task-api/` | Node.js/Express service, Prisma/SQLite persistence, JWT & WebAuthn |

Current verification: the backend test suite passes **55 tests across 6 suites**, and all five Prisma migrations apply cleanly, including the WebAuthn migration.

---

## 2. System Analyst Presentation Guide

### 2.1 System Architecture — Separation of Concerns

The system follows a clean three-tier separation:

1. **Flutter frontend (`stockflow_app/lib/`)**
   - `main.dart` — application shell, role-based routing (`AuthGate` → USER/ADMIN dashboards), navigation (Dashboard, Products, Scan, Alerts, Settings) and voice-command dispatch.
   - `api_service.dart` — a single typed HTTP client that owns the JWT (`shared_preferences`), builds request headers, paginates list endpoints and maps the backend's `{ success, data }` envelopes into Dart models (`Product`, `StockMovement`, `AuthResult`, `AppUser`).
   - `inventory_controller.dart` — in-memory state plus the wall-clock timestamp of the last successful fetch used by the sync panel.
   - `biometric_service.dart` — wraps `local_auth`, stores the opt-in flag and a stable per-install device token.
   - `voice_assistant.dart` — speech recognition, text-to-speech and command parsing.
   - `theme.dart` and `widgets/common/` — the accessible design system.

2. **Node.js/Express backend (`my-project/task-api/src/`)**
   - Layered as **routes → controllers → services → Prisma**, with cross-cutting **middleware** for auth, validation, rate limiting, uploads and error handling.
   - `routes/index.js` mounts `/auth`, `/products`, `/movements`, `/users`; `auth.routes.js` additionally mounts `/auth/webauthn`.
   - `app.js` configures Helmet, CORS, JSON parsing, the API rate limiter, static uploads and a `/health` endpoint; `server.js` handles graceful shutdown.

3. **SQLite database via Prisma 6**
   - `prisma/schema.prisma` defines `User`, `WebAuthnCredential`, `WebAuthnChallenge`, `Product` and `StockMovement`.
   - SQLite has no native Prisma enums or scalar lists, so roles (`ADMIN`/`USER`) and WebAuthn transports are validated at the API boundary and stored as strings/JSON respectively.

Data flow for a typical mutation: Flutter `ApiService` → HTTP request with `Authorization: Bearer <JWT>` → Express route → `authLimiter`/`apiLimiter` → `protect` middleware → Zod `validate` → controller → service (Prisma transaction) → JSON envelope → Flutter model → controller state → UI.

### 2.2 Integration Flow — WebAuthn (Biometric) Authentication

The WebAuthn implementation uses a **hybrid flow** that pairs a server-issued challenge with the device's native biometric prompt, and is designed to be upgraded to full platform passkey cryptography in production. The current client-side assertion is intentionally mocked (`api_service.dart` contains `TODO` comments to replace it with a real authenticator plugin such as `passkeys`).

**Registration (enrol a device after password login):**
1. `ApiService.webauthnRegisterWithBiometrics()` calls `GET /api/auth/webauthn/register/options` with the session JWT. The backend generates registration options via `@simplewebauthn/server`, persists a challenge row and returns `{ challengeId, options }`.
2. `BiometricService.authenticate()` shows the native Face ID / fingerprint prompt (`local_auth`, `biometricOnly: true`).
3. On success the client posts `POST /api/auth/webauthn/register/verify` with the challenge id and a registration response; the backend consumes the challenge, verifies the attestation, stores the credential and marks the device as enrolled. `SettingsScreen` only enables the toggle after the backend accepts registration.

**Login (passwordless sign-in):**
1. `GET /api/auth/webauthn/login/options` (public; optional `?email=`) returns a challenge id and authentication options. Without `allowCredentials` the client uses a discoverable (resident) passkey.
2. `local_auth` confirms the user is the device owner.
3. `POST /api/auth/webauthn/login/verify` submits the assertion. The backend consumes the challenge, verifies the signature against the stored public key, updates the signature counter and `lastUsedAt`, issues a **JWT** and returns the public user record.
4. `AuthGate` restores/accepts the session and routes by role. Any biometric failure leaves the password form usable with a friendly SnackBar explaining the fallback.

### 2.3 API Contracts — WebAuthn Endpoints

All routes are mounted under `/api/auth/webauthn`. Every response uses the standard envelope `{ "success": true, "data": { ... } }`; errors use a consistent `{ success: false, error: { code, message } }` shape.

| Method | Endpoint | Auth | Request | Response `data` |
| --- | --- | --- | --- | --- |
| `GET` | `/api/auth/webauthn/register/options` | Bearer JWT (required) | — | `{ challengeId, options }` — registration options with `excludeCredentials` |
| `POST` | `/api/auth/webauthn/register/verify` | Bearer JWT (required) | `{ challengeId, response }` (see below) | `{ verified: true, credential }` |
| `GET` | `/api/auth/webauthn/login/options` | Public | Query `?email=` (optional) | `{ challengeId, options }` — authentication options |
| `POST` | `/api/auth/webauthn/login/verify` | Public | `{ challengeId, response }` (see below) | `{ user, token }` |

**Registration verify payload** (validated by Zod `registrationVerifySchema`):
```json
{
  "challengeId": "<string>",
  "response": {
    "id": "<credential id, base64url>",
    "rawId": "<credential id, base64url>",
    "type": "public-key",
    "authenticatorAttachment": "internal",
    "clientExtensionResults": {},
    "response": {
      "clientDataJSON": "<base64url>",
      "attestationObject": "<base64url>",
      "transports": ["internal", "usb"]
    }
  }
}
```

**Authentication verify payload** (validated by Zod `authenticationVerifySchema`):
```json
{
  "challengeId": "<string>",
  "response": {
    "id": "<credential id, base64url>",
    "rawId": "<credential id, base64url>",
    "type": "public-key",
    "clientExtensionResults": {},
    "response": {
      "clientDataJSON": "<base64url>",
      "authenticatorData": "<base64url>",
      "signature": "<base64url>",
      "userHandle": null
    }
  }
}
```

The backend validates only the outer shape and the fields it consumes; cryptographic verification is delegated to `@simplewebauthn/server`. Credential identifiers and public keys are converted between raw bytes and base64url via helpers in `src/utils/webauthn.js`.

### 2.4 Security

- **Challenge-based authentication:** every options request creates a `WebAuthnChallenge` row with a type (`registration`/`authentication`), optional `userId`, and an `expiresAt` (default TTL **5 minutes**, configurable via `WEBAUTHN_CHALLENGE_TTL_MS`). Expired rows are cleaned up opportunistically. Challenges are **single-use**: a `deleteMany` "claim" makes concurrent submissions safe — only one request can consume a given challenge; replay yields `CHALLENGE_INVALID`.
- **Verification:** `@simplewebauthn/server` v13 verifies against `expectedChallenge`, `expectedOrigin` and `expectedRPID`; user verification is `required` or `preferred` by configuration. Registration rejects duplicate credential IDs (`CREDENTIAL_IN_USE`); authentication rejects unknown credentials and credentials belonging to another account. The signature **counter** and `lastUsedAt` are updated on each login to detect cloned authenticators.
- **JWT issuance:** `signToken` signs a `{ sub: userId }` payload with `HS256`, `issuer: 'task-api'`, `audience: 'task-api-client'` and a default 7-day expiry. Production startup rejects a `JWT_SECRET` shorter than 32 characters. `protect` validates the bearer token and reloads the user from the database; `requireAdmin` enforces role-based access.
- **Transport & boundary hardening:** Helmet security headers, `x-powered-by` disabled, a 100 kb JSON body limit, express-rate-limit (global API limiter and a stricter auth limiter that skips successful requests), and Zod request validation.
- **CORS configuration:** allowed origins come from `CORS_ORIGIN` (methods `GET, POST, PATCH, DELETE, OPTIONS`; headers `Content-Type, Authorization`; `204` preflight). Production refuses to start with a wildcard (`*`) origin. WebAuthn origins are likewise validated to match the configured relying-party ID (`WEBAUTHN_RP_ID`), since an origin/RP-ID mismatch breaks every browser passkey ceremony.

---

## 3. Frontend Engineering Report (Flutter)

### 3.1 Tech Stack

- **Flutter / Dart** (SDK `^3.14.0`), Material 3 (`useMaterial3: true`) with a seeded light/dark `ColorScheme`.
- **`local_auth` `^3.0.3`** for native Face ID / fingerprint prompts; platform support is gated so unsupported targets (Linux desktop, web) fall back cleanly to password login.
- Supporting packages: `http`, `shared_preferences` (JWT, biometric opt-in and device token), `image_picker` (product photos), `speech_to_text` and `flutter_tts` (voice assistant), `http_parser`, `cupertino_icons`; `flutter_lints` for static analysis.

### 3.2 The HCI Process — Phase 1 Audit

The audit applied WCAG 2.2 AA fixes across the app, documented in code with issue references and codified in the design system so fixes are inherited rather than re-applied per screen:

- **Contrast ratios:** foreground/background pairs were rewritten as semantic tokens with documented ratios (e.g. `error` 6.54:1, `success` 6.50:1, `warning` 5.93:1, `info` 7.34:1, `accentBlue` 6.39:1, `neutral` 8.06:1 on white). The old secondary text (`onSurface` at 58% opacity, 4.16:1) was replaced by solid `secondaryLight`/`secondaryDark` values; input borders and focus rings meet the 3:1 non-text threshold.
- **Focus rings:** a visible 2.5px focus indicator (`_focusSide` in `theme.dart`, `AppTappable` in `app_focus.dart`) appears on keyboard focus, covering WCAG 2.4.7; custom tappables also support Enter/Space/Select activation and expose semantic button roles.
- **Target sizes:** Material buttons, icon buttons and text buttons were given 48px minimum sizes (exceeding the 44px/wcag target), and tappable cards can be padded to the 24×24 / 44×44 minimum.
- **Removing false affordances:** dead tappable icons (e.g. the non-functional `Icons.more_horiz` on metric tiles — audit issue #10) were removed; non-interactive content uses `AppSemanticGroup` instead of fake buttons.
- **Text scaling & layout:** no text style smaller than 12px; sizes live in `TextTheme` so the OS text scaler still applies. Dialogs were width-capped to avoid overflowing 360dp phones (audit issue #6), and errors are announced through `Semantics(liveRegion: true)`.

### 3.3 Design System — `lib/widgets/common/`

A barrel file (`common.dart`) exports a shared component library used by both USER and ADMIN screens:

- `app_button.dart` — `AppButton` with variants (filled, tonal, outlined, text, destructive), 48px targets, focus ring, loading state and explicit semantic labels.
- `app_dialog.dart` — `showAppDialog`, a width-capped, focus-managed dialog with first-field autofocus and an unsaved-changes ("Discard changes?") guard.
- `app_focus.dart` — `AppTappable` (semantic button + keyboard activation + focus ring) and `AppSemanticGroup`.
- `app_header.dart` — shared dashboard header (audit issue #13).
- `app_metric_tile.dart` — metric tile with the dead affordance removed and skeleton placeholders instead of misleading zeros.
- `app_quick_action.dart` and `app_header.dart` — consistent navigation and action patterns.
- `app_skeleton.dart` — `AppSkeleton` shimmer, excluded from semantics and honouring reduced-motion settings.
- `app_status_pill.dart` — `AppStatusPill`, the accessible status component.
- `app_text_field.dart` — `AppTextField` with persistent labels, autofill hints, error text and 48px+ rows.

**Semantic colour tokens** (`theme.dart`): `error`/`errorContainer`, `success`/`successContainer`, `warning`/`warningContainer`, `info`/`infoContainer`, `accentBlue`, `accentPurple`, `neutral`, plus dark-mode counterparts. `AppTone` and helpers `statusForeground()` / `statusSurface()` centralise contrast-safe foregrounds and brightness-aware tints. A migration guide in `widgets/common/README.md` gives call-site replacements and a phased order (theme → login → dialogs → tiles → skeletons → analysis/screen-reader pass).

### 3.4 Core Workflow Upgrades

- **Dynamic status pill:** `AppStatusPill` derives tone and label from real controller state (audit issue #7). In the dashboard hero, `error != null` → "Offline" (danger), `loading` → "Syncing" (info), otherwise "Live data" (success), with matching icon and connection message. Status is always carried by text, not colour alone; compact forms ("OUT"/"LOW"/"OK") share one source of truth (`stockStatusLabel`).
- **Skeleton loading:** `AppSkeleton` replaces bare spinners and zero-valued metrics (audit issue #14). The value hero shows shimmer blocks for the amount and unit count while fetching; session restore uses a labelled `Semantics(label: 'Restoring your session', liveRegion: true)` state. Skeletons are excluded from accessibility semantics and stop animating when reduced motion is requested.
- **Undo stock action:** `showStockActionDialog` returns a `StockActionResult` (product, action, amount, previous quantity) and shows an 8-second SnackBar with an **Undo** action. Undo either reverses "Stock in"/"Stock out" or, for an "Adjustment", re-reads the current product and restores `previousQty` so the delta is relative to post-change state. Pre-validation prevents a stock-out from driving inventory negative.

### 3.5 Premium Features — Voice Assistant

`voice_assistant.dart` wraps `speech_to_text` and `flutter_tts` in a user-facing service:

- `VoiceCommand.parse()` recognises intents: **search** (`"Search for …"`), **add stock** (`"Add 20 units of …"`), **low stock** (`"What is low on stock?"`) and **unknown**.
- `VoiceAssistantFab` is a push-to-talk control with a pulsing ring that respects reduced-motion settings, plus a **text fallback** dialog for noisy environments.
- Platform error codes are translated into friendly messages (permission denied, no speech, generic failure) so the UI never interprets raw codes.
- `_handleVoiceCommand` applies commands to live state: search navigates to Products with a filter, add-stock opens the stock form pre-filled, and low-stock speaks the count via TTS.
- The Scan/Sync/Alert capabilities described in §1 are wired into navigation and the alerts centre, with a real "last synced" timestamp replacing fabricated "0 pending changes" values.

---

## 4. Backend Engineering Report (Node.js/Express)

### 4.1 Tech Stack

**Node.js ≥ 20**, **Express 5.3**, **Prisma 6.19.3** with `@prisma/client` over **SQLite**, **JWT** (`jsonwebtoken` 9), **Zod 4** validation, **Jest 30** + **supertest** for testing, plus Helmet, CORS, express-rate-limit, Multer (image uploads) and bcrypt 6. Scripts cover `dev` (nodemon), `start`, `prisma:generate`, `migrate:dev`/`migrate:deploy`, `seed`, `admin:promote`, `lint` and `test`.

### 4.2 Database Changes

The WebAuthn migration (`20261210183030_add_webauthn`) adds two models:

- **`WebAuthnCredential`** — one registered passkey per device: `credentialID` (unique, base64url), `publicKey` (base64url COSE key), `counter` (clone detection), `transports` (JSON-encoded array, e.g. `["internal","usb"]`), `deviceType` (`single_device`/`multi_device`), `backedUp`, `createdAt`, `lastUsedAt`, and a cascading `userId` relation to `User`. Indexed by `userId` and uniquely by `credentialID`.
- **`WebAuthnChallenge`** — short-lived, single-use challenge: `challenge`, `type` (`registration`/`authentication`), nullable `userId` (null for discoverable login), `expiresAt` and `createdAt`, indexed by `expiresAt` for cleanup.

`User` gains a `credentials` relation. SQLite constraints are reflected in Zod schemas and middleware rather than Prisma enums.

### 4.3 WebAuthn Security

Services in `src/services/webauthn.service.js` drive all four ceremonies. `createChallenge` purges expired rows and writes a new challenge with the configured TTL. `consumeChallenge` validates type, expiry and user binding, then atomically claims the challenge with `deleteMany` so replay/concurrent submission fails. Registration verifies attestation with `@simplewebauthn/server`, rejects duplicate credentials, and stores the public key, transports and device flags. Authentication verifies the assertion, rejects unknown/mismatched credentials, updates the counter/device metadata and issues a JWT via `signToken`. All inputs are shape-validated by Zod before the service layer.

### 4.4 Testing

The suite comprises **6 suites and 55 passing tests** (`products`, `movements`, `auth`, `webauthn`, `avatar`, `product-images`), run with `jest --runInBand --detectOpenHandles` and backed by a test database that applies all five migrations in `globalSetup`. Coverage includes WebAuthn option generation, challenge consumption/replay protection, verification paths, stock-out rejection (`INSUFFICIENT_STOCK`), authentication and role/authorization behaviour, image upload and avatar handling. The full run completes successfully in roughly 25 seconds.

---

## 5. Summary of HCI Fixes (Before vs. After)

| # | Issue | Before | After |
| --- | --- | --- | --- |
| 1 | **Negative inventory bug** | A stock-out could reduce quantity below zero. | Client validation blocks `"Cannot issue X units — only Y available"` (HCI #5); backend `movement.service.create` rejects `action: 'out'` exceeding `product.qty` with `INSUFFICIENT_STOCK` inside a Prisma transaction; an 8-second **Undo** SnackBar reverses any stock change. |
| 2 | **False affordances** | Dead `Icons.more_horiz` icons and fake tappable rows suggested actions that did nothing (audit issue #10). | Dead icons removed; non-interactive content wrapped in `AppSemanticGroup`, and only genuine actions use `AppTappable`/`AppButton`. |
| 3 | **Misleading loading states** | Bare spinners and fabricated `"0"` metrics / `"0 pending changes"` displayed as real data (audit issue #14). | `AppSkeleton` shimmer placeholders and labelled, live-region loading announcements; sync centre shows the real last-synced timestamp. |
| 4 | **Contrast failures on status pills** | 10px, opacity-blended `StatusPill`; secondary text at 58% opacity measured 4.16:1. | `AppStatusPill` with 12px text, 4.5:1+ foregrounds on tinted surfaces in light and dark themes, explicit text labels, and solid secondary tokens. |
| 5 | **Weak keyboard focus & small targets** | No visible focus indicator; ad-hoc tap targets below guidance. | Visible 2.5px focus ring, Enter/Space activation, and 48px minimum button targets across the shared component library. |
| 6 | **Rigid dialog layout** | Fixed 460px dialogs overflowed 360dp phones (audit issue #6). | Width-capped, adaptive dialogs with a discard guard and autofocused first field. |

---

## 6. Next Steps & Future Roadmap

1. **Deploy backend to production.** Run `prisma migrate deploy`, require explicit `CORS_ORIGIN` and `WEBAUTHN_ORIGIN` allowlists, set a ≥32-character `JWT_SECRET`, configure the RP ID/origin for the production domain, and enable rate limiting and graceful shutdown in the deployment environment.
2. **Integrate `local_auth` on physical devices and complete passkey support.** Replace the mocked WebAuthn assertion bodies in `api_service.dart` (the documented `TODO`s) with a real platform authenticator plugin (e.g. `passkeys`) so `local_auth`-gated ceremonies become genuine WebAuthn registrations/authentications on Android and iOS devices; verify fingerprint/Face ID enrollment end-to-end.
3. **Final screen-reader pass.** Complete Phase 3 of the migration guide: re-run `flutter analyze` and `flutter test`, then perform a TalkBack/VoiceOver and keyboard-only traversal of every screen, confirming live-region announcements, focus order, target sizes and the absence of colour-only status cues before sign-off.
