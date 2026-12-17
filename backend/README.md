# Inventory API

Production-oriented Stock/Inventory Management REST API built with Node.js, Express 5, Prisma + SQLite, JWT authentication and bcrypt password hashing.

## Requirements

- Node.js 20 or newer
- npm 9 or newer

## Setup

```bash
npm install
cp .env.example .env
# Edit .env and set a strong JWT_SECRET (32+ characters)
npm run prisma:generate
npm run migrate:deploy
npm run dev
```

The server listens on `http://localhost:3000` by default. `GET /health` is a public health check. Set `PORT` in `.env` if that port is already in use (the local `.env` uses `3001` because another service occupies port `3000` on this machine).

## Scripts

| Command | Purpose |
|---|---|
| `npm run build` | Generate the Prisma client and run ESLint |
| `npm run dev` | Start with nodemon |
| `npm start` | Start in production mode |
| `npm test` | Run the Jest + supertest integration suite against an isolated SQLite database |
| `npm run lint` | Run ESLint |
| `npm run migrate:dev` | Create/apply migrations during development |
| `npm run migrate:deploy` | Apply migrations in production |
| `npm run seed` | No-op; the project ships with no demo/test data |
| `npm run admin:promote -- <email>` | Grant ADMIN to an existing registered user |

## API

All responses use `{ "success": true, "data": ... }` or `{ "success": false, "error": { "code", "message", "details?" } }`.

### Auth (public)

| Method | Path | Body | Notes |
|---|---|---|---|
| POST | `/api/auth/register` | `name`, `email`, `password` | 201, returns `{ user, token }`; new users always get role `USER`; password is bcrypt-hashed and never returned |
| POST | `/api/auth/login` | `email`, `password` | 200, returns `{ user, token }` |
| GET | `/api/auth/me` | — | Requires Bearer token |

Roles are stored as `ADMIN` or `USER` (default `USER`). SQLite has no native Prisma enums, so the allowed values are enforced at the API boundary. The role is included in auth responses and is resolved from the database on every authenticated request, so it cannot be forged in a JWT.

No demo or test accounts are seeded. `npm run seed` is a safe no-op that creates nothing. To bootstrap an administrator, register a real user normally and then promote that existing account:

```bash
# 1. Register through the public API (or have the user do it in the app)
curl -X POST http://localhost:3000/api/auth/register \
  -H 'Content-Type: application/json' \
  -d '{"name":"Real Admin","email":"real.admin@yourcompany.com","password":"<strong-unique-password>"}'

# 2. Promote that registered user (no password is set or logged by this script)
npm run admin:promote -- real.admin@yourcompany.com
```

The command normalizes the email to match registration, refuses unknown emails, is idempotent, and explicitly rejects the old demo addresses. It only updates `role` on an existing user — it never creates accounts or assigns credentials.

### Passkeys / WebAuthn

Passkeys (Face ID, fingerprint, Windows Hello, security keys) can be added to a password-created account and then used to log in without a password. The browser must use `@simplewebauthn/browser` (matching major version 13) to turn the server options into credentials.

| Method | Path | Auth | Notes |
|---|---|---|---|
| GET | `/api/auth/webauthn/register/options` | Bearer token | Returns `{ challengeId, options }`; excludes passkeys already on the account |
| POST | `/api/auth/webauthn/register/verify` | Bearer token | Body: `{ challengeId, response }` from `startRegistration()`; stores the credential and returns `{ verified, credential }` |
| GET | `/api/auth/webauthn/login/options` | Public | Optional `?email=` scopes the request to that account's passkeys; omit for discoverable passkeys |
| POST | `/api/auth/webauthn/login/verify` | Public | Body: `{ challengeId, response }` from `startAuthentication()`; returns `{ user, token }` — the same JWT shape as password login |

`options.challenge` must be passed back through the browser's authenticator response. Challenges are stored in `webauthn_challenges`, expire after `WEBAUTHN_CHALLENGE_TTL_MS` (default 5 minutes) and are single-use. Stored credentials (`webauthn_credentials`) include the base64url public key, signature counter, transports, device type and backup flag; the counter is updated after every successful login to detect cloned authenticators.

Configuration (see `.env.example`):

| Variable | Default | Purpose |
|---|---|---|
| `WEBAUTHN_RP_ID` | `localhost` | Relying-party ID — must match the frontend hostname |
| `WEBAUTHN_ORIGIN` | `http://localhost:3000` | Exact frontend origin (or comma-separated list); scheme, host and port must match the browser |
| `WEBAUTHN_RP_NAME` | `StockFlow` | User-visible name in the passkey prompt |
| `WEBAUTHN_CHALLENGE_TTL_MS` | `300000` | Challenge lifetime |
| `WEBAUTHN_REQUIRE_USER_VERIFICATION` | `false` | Set `true` to require PIN/biometric on every use |

`CORS_ORIGIN` accepts a comma-separated allowlist, and in production must be explicit (no `*`). It must include the same origin as `WEBAUTHN_ORIGIN`, otherwise the browser will block the passkey requests.

### Products (Bearer token required)

| Method | Path | Role | Notes |
|---|---|---|---|
| GET | `/api/products` | USER or ADMIN | Query: `search`, `sort`, `page`, `limit`. Returns `{ products, meta }` |
| GET | `/api/products/scan/:barcode` | USER or ADMIN | Lookup a product by barcode; 404 `PRODUCT_NOT_FOUND` if missing |
| GET | `/api/products/:id` | USER or ADMIN | 404 with `PRODUCT_NOT_FOUND` if missing |
| POST | `/api/products` | ADMIN only | `name` and `sku` required; optional `barcode`, `qty`, `reorderLevel`, `costPrice`, `sellingPrice`, `imageUrl` |
| PATCH | `/api/products/:id` | ADMIN only | Any mutable field (including `imageUrl`); 400 if empty. Duplicate SKU returns 409 |
| DELETE | `/api/products/:id` | ADMIN only | 204; cascades to the product's stock movements and removes its stored image |
| POST | `/api/products/images` | ADMIN only | `multipart/form-data` with field `image`; returns `{ imageUrl }` for use in create/update payloads |
| POST | `/api/products/:id/image` | ADMIN only | Uploads `image` and sets the product's `imageUrl`, deleting the previous file |

Non-admin write attempts return 403 with code `FORBIDDEN`. `sku` is unique. Sort values: `name_asc | name_desc | sku_asc | sku_desc | qty_asc | qty_desc`.

### Stock movements (Bearer token required)

| Method | Path | Notes |
|---|---|---|
| GET | `/api/movements` | Query: `productId`, `action`, `sort`, `page`, `limit`. Returns `{ movements, meta }` and a product summary per movement |
| POST | `/api/movements` | `productId`, `action`, `quantity` (positive integer), optional `note` |
| GET | `/api/movements/:id` | 404 with `MOVEMENT_NOT_FOUND` if missing |

Allowed actions: `in` (increases product `qty`) and `out` (decreases it). An `out` movement that exceeds available stock returns 400 with `INSUFFICIENT_STOCK`; the quantity update and movement record are written in one transaction. SQLite has no native Prisma enums, so actions are validated at the API boundary.

### Profile picture (Bearer token required)

| Method | Path | Notes |
|---|---|---|
| POST | `/api/users/me/avatar` | `multipart/form-data` with field `avatar`; JPEG/PNG/WebP up to 2 MB; returns `user.avatarUrl` |
| DELETE | `/api/users/me/avatar` | Clears `avatarUrl` and removes the stored file |

Uploaded files are served from `GET /uploads/:filename`. `avatarUrl` and `role` are included in register/login and `/api/auth/me` responses. Product images are uploaded through the ADMIN-only product image routes above and stored in the same `/uploads` directory.

### Example

```bash
TOKEN=$(curl -s -X POST http://localhost:3000/api/auth/register \
  -H 'Content-Type: application/json' \
  -d '{"name":"Jane","email":"jane@example.com","password":"Password123!"}' \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["token"])')

curl -X POST http://localhost:3000/api/products \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"name":"Wireless Mouse","sku":"MOUSE-001","qty":10,"reorderLevel":5}'

curl -X POST http://localhost:3000/api/movements \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"productId":"<product-id>","action":"in","quantity":5,"note":"Restock"}'

curl -H "Authorization: Bearer $TOKEN" 'http://localhost:3000/api/products?page=1&limit=10'
```

## Architecture

`routes → middleware (rate limit, JWT, role check, Zod validation, file upload) → controllers → services → Prisma`. All `/api/products` and `/api/movements` routes require a valid JWT; product writes and image uploads additionally require the `ADMIN` role. Stock changes are applied transactionally so the movement record and product quantity stay in sync. Deleting a product cascades to its movements. Errors are normalized by a centralized handler, including Prisma and multer errors.

Security measures: helmet, CORS allowlist, request size limits, rate limiting (stricter on auth routes), bcrypt cost 12, JWT issuer/audience claims, dummy hash comparison for unknown emails, MIME allowlist and size cap for uploads, unique server-generated filenames, path-basename deletion of old avatars, and no password fields in any response.

## Production notes

- Set `NODE_ENV=production`, a strong `JWT_SECRET`, and a restrictive `CORS_ORIGIN`.
- Set `WEBAUTHN_RP_ID` to your production domain and `WEBAUTHN_ORIGIN` to the exact HTTPS frontend origin; the app refuses to start if they do not match.
- Run `npm run migrate:deploy` before starting the app.
- SQLite is file-based and suited to a single application instance. For horizontal scaling, switch the Prisma datasource to PostgreSQL and adjust the URL in `.env`.
- Avatar uploads use local disk (`UPLOAD_DIR`, default `./uploads`). For multi-instance deployments, replace multer's disk storage with object storage (S3/Cloudinary) and store the returned URL in `User.avatarUrl`.
- Removing the seed script only prevents demo data from being *recreated*. If an existing database was seeded before, delete those rows before deploying (e.g. `demo@example.com`, `admin@example.com` and the sample products). Do not copy `prisma/dev.db` into production.
