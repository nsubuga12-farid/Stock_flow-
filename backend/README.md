# StockFlow Backend API

[← Back to root README](../README.md)

Node.js / Express 5 REST API for StockFlow, using Prisma ORM with SQLite, JWT authentication, bcrypt password hashing, and optional passkey (WebAuthn) login.

## Setup

Requirements: **Node.js 20+** and **npm 9+**.

```bash
cd backend
npm install
cp .env.example .env   # then edit .env (set a strong JWT_SECRET)
npm run prisma:generate
npm run migrate:deploy
npm run dev
```

The API listens on `http://localhost:3001` and `GET /health` is a public health check.

### Environment variables (`.env`)

| Variable | Example / Default | Purpose |
| --- | --- | --- |
| `PORT` | `3001` | Server port (used by `run_all.sh` and `frontend/lib/api_service.dart`) |
| `JWT_SECRET` | 32+ random characters | Secret used to sign JWTs — **change this from `.env.example`** |
| `JWT_EXPIRES_IN` | `7d` | Token lifetime |
| `DATABASE_URL` | `"file:./dev.db"` | SQLite database location |
| `NODE_ENV` | `development` | Runtime environment |
| `CORS_ORIGIN` | `*` (dev), explicit allowlist (prod) | Allowed frontend origins, comma-separated |
| `WEBAUTHN_RP_ID` | `localhost` | Relying-party ID, must match the frontend hostname |
| `WEBAUTHN_ORIGIN` | `http://localhost:3001` | Exact frontend origin for passkeys |
| `WEBAUTHN_RP_NAME` | `StockFlow` | Passkey prompt name |
| `WEBAUTHN_CHALLENGE_TTL_MS` | `300000` | Challenge lifetime (ms) |
| `WEBAUTHN_REQUIRE_USER_VERIFICATION` | `false` | Require PIN/biometric on each passkey use |
| `RATE_LIMIT_WINDOW_MS` / `RATE_LIMIT_MAX` | `900000` / `100` | General API rate limit |
| `AUTH_RATE_LIMIT_MAX` | `10` | Stricter auth route rate limit |
| `UPLOAD_DIR` / `MAX_AVATAR_BYTES` | `./uploads` / `2097152` | Upload folder and avatar size cap |

### Prisma commands

| Command | Purpose |
| --- | --- |
| `npm run prisma:generate` | Generate the Prisma Client after schema changes |
| `npm run migrate:dev` | Create and apply a migration during development |
| `npm run migrate:deploy` | Apply pending migrations (use before starting in production) |
| `npm run seed` | Safe no-op — no demo data is seeded |
| `npm run admin:promote -- <email>` | Grant `ADMIN` to an existing registered user |

Other scripts: `npm run dev` (nodemon), `npm start` (production), `npm test` (Jest + supertest), `npm run lint`, `npm run build`.

## API Endpoints

Base URL: `http://localhost:3001`. Responses use `{ "success": true, "data": ... }` or `{ "success": false, "error": { "code", "message", "details?" } }`.

| Method | Endpoint | Access | Description |
| --- | --- | --- | --- |
| GET | `/health` | Public | Health check (`status: ok`, uptime, timestamp) |
| GET | `/uploads/:filename` | Public | Serve uploaded product images and avatars |
| POST | `/api/auth/register` | Public | Register a user (role `USER`); returns `{ user, token }` |
| POST | `/api/auth/login` | Public | Email/password login; returns `{ user, token }` |
| GET | `/api/auth/me` | Bearer | Get the currently authenticated user |
| GET | `/api/auth/webauthn/register/options` | Bearer | Passkey registration options (`{ challengeId, options }`) |
| POST | `/api/auth/webauthn/register/verify` | Bearer | Verify and store passkey (`{ challengeId, response }`) |
| GET | `/api/auth/webauthn/login/options` | Public | Passkey login options (optional `?email=`) |
| POST | `/api/auth/webauthn/login/verify` | Public | Verify passkey; returns `{ user, token }` |
| GET | `/api/products` | USER or ADMIN | List products (`search`, `sort`, `page`, `limit`); returns `{ products, meta }` |
| GET | `/api/products/scan/:barcode` | USER or ADMIN | Look up a product by barcode |
| GET | `/api/products/:id` | USER or ADMIN | Get a product by ID |
| POST | `/api/products` | ADMIN | Create a product (`name`, `sku` required; `barcode`, `qty`, `reorderLevel`, `costPrice`, `sellingPrice`, `imageUrl` optional) |
| PATCH | `/api/products/:id` | ADMIN | Update product fields |
| DELETE | `/api/products/:id` | ADMIN | Delete product, cascade its movements and remove its image |
| POST | `/api/products/images` | ADMIN | Upload product image (`multipart/form-data`, field `image`); returns `{ imageUrl }` |
| POST | `/api/products/:id/image` | ADMIN | Upload and attach an image to a product |
| GET | `/api/movements` | USER or ADMIN | List stock movements (`productId`, `action`, `sort`, `page`, `limit`) |
| POST | `/api/movements` | USER or ADMIN | Record a movement (`productId`, `action`: `in`/`out`, `quantity`, optional `note`) |
| GET | `/api/movements/:id` | USER or ADMIN | Get a movement by ID |
| GET | `/api/users` | ADMIN | List users |
| PUT | `/api/users/:id/role` | ADMIN | Update a user's role (`ADMIN` or `USER`) |
| POST | `/api/users/me/avatar` | USER or ADMIN | Upload profile picture (field `avatar`, JPEG/PNG/WebP ≤ 2 MB) |
| DELETE | `/api/users/me/avatar` | USER or ADMIN | Clear profile picture and remove the stored file |

### Roles & creating an admin

Roles are `ADMIN` or `USER` (default `USER`), resolved from the database on every authenticated request, so the JWT role claim cannot be forged. No demo accounts are seeded. Register a user normally, then promote them:

```bash
curl -X POST http://localhost:3001/api/auth/register \
  -H 'Content-Type: application/json' \
  -d '{"name":"Real Admin","email":"real.admin@yourcompany.com","password":"<strong-password>"}'

npm run admin:promote -- real.admin@yourcompany.com
```

### Example requests

```bash
TOKEN=$(curl -s -X POST http://localhost:3001/api/auth/login \
  -H 'Content-Type: application/json' \
  -d '{"email":"real.admin@yourcompany.com","password":"<strong-password>"}' \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["token"])')

curl -X POST http://localhost:3001/api/products \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"name":"Wireless Mouse","sku":"MOUSE-001","qty":10,"reorderLevel":5}'

curl -X POST http://localhost:3001/api/movements \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"productId":"<product-id>","action":"in","quantity":5,"note":"Restock"}'
```

## Architecture

`routes → middleware (rate limit, JWT, role check, Zod validation, file upload) → controllers → services → Prisma`. Stock changes are applied in a transaction so movement records and product quantities stay in sync; `out` movements beyond available stock return `400 INSUFFICIENT_STOCK`. Password hashes are never returned, and errors are normalized by a central handler.

For production, set a strong `JWT_SECRET`, restrict `CORS_ORIGIN`, point `WEBAUTHN_ORIGIN` at the exact HTTPS frontend origin, run `npm run migrate:deploy`, and use `NODE_ENV=production`. SQLite is file-based and suited to a single instance; switch the Prisma datasource to PostgreSQL for horizontal scaling.
