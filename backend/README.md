# StockFlow Backend API

[← Back to root README](../README.md)

Node.js 20+ and Express 5 REST API for StockFlow, using Prisma ORM with SQLite, JWT authentication, bcrypt password hashing, and optional WebAuthn passkey login.

## Setup

Requirements: Node.js 20+, npm 9+.

### Windows

Open Command Prompt or PowerShell in the repository root and run:

```bat
cd backend
copy .env.example .env
npm install
npx prisma generate
npx prisma db push
npm run dev
```

### Linux and macOS

```bash
cd backend
cp .env.example .env
npm install
npx prisma generate
npx prisma db push
npm run dev
```

Set a strong `JWT_SECRET` in `backend/.env` before running outside local development. The `.env` file is loaded from the `backend` directory by `dotenv`.

The API listens on `http://localhost:3001`. Health check: `http://localhost:3001/health`.

From the repository root, `run_all.bat` on Windows or `./run_all.sh` on Linux and macOS starts the backend and the Flutter web app together.

### Environment variables

| Variable | Example / Default | Purpose |
| --- | --- | --- |
| `PORT` | `3001` | Server port, used by `run_all.sh`, `run_all.bat`, and `frontend/lib/api_service.dart` |
| `JWT_SECRET` | 32+ random characters | Signs JWTs; change this from `.env.example` |
| `JWT_EXPIRES_IN` | `7d` | Token lifetime |
| `DATABASE_URL` | `"file:./dev.db"` | SQLite database location |
| `NODE_ENV` | `development` | Runtime environment |
| `CORS_ORIGIN` | `*` in dev, explicit allowlist in production | Allowed frontend origins, comma-separated |
| `WEBAUTHN_RP_ID` | `127.0.0.1` | Relying-party ID; must match the hostname in `WEBAUTHN_ORIGIN` |
| `WEBAUTHN_ORIGIN` | `http://127.0.0.1:8080` | Exact frontend origin for passkeys |
| `WEBAUTHN_RP_NAME` | `StockFlow` | Passkey prompt name |
| `WEBAUTHN_CHALLENGE_TTL_MS` | `300000` | Challenge lifetime in milliseconds |
| `WEBAUTHN_REQUIRE_USER_VERIFICATION` | `false` | Require a PIN or biometric on each passkey use |
| `RATE_LIMIT_WINDOW_MS` / `RATE_LIMIT_MAX` | `900000` / `100` | General API rate limit |
| `AUTH_RATE_LIMIT_MAX` | `10` | Stricter auth route rate limit |
| `UPLOAD_DIR` / `MAX_AVATAR_BYTES` | `./uploads` / `2097152` | Upload folder and avatar size cap in bytes |

### Prisma commands

| Command | Purpose |
| --- | --- |
| `npx prisma generate` | Generate the Prisma Client after schema changes |
| `npx prisma db push` | Sync the schema to SQLite during local development |
| `npm run prisma:generate` | Generate the Prisma Client after schema changes |
| `npm run migrate:dev` | Create and apply a migration during development |
| `npm run migrate:deploy` | Apply pending migrations before starting in production |
| `npm run seed` | No-op; no demo data is seeded |
| `npm run admin:promote -- <email>` | Grant `ADMIN` to an existing registered user |

Other scripts: `npm run dev` runs nodemon, `npm start` runs production, `npm test` runs Jest and supertest, `npm run lint` runs ESLint, `npm run build` generates the Prisma Client and runs ESLint.

## API Endpoints

Base URL: `http://localhost:3001`. Responses use `{ "success": true, "data": ... }` or `{ "success": false, "error": { "code", "message", "details?" } }`.

| Method | Endpoint | Access | Description |
| --- | --- | --- | --- |
| GET | `/health` | Public | Health check returning `status: ok`, uptime, and timestamp |
| GET | `/uploads/:filename` | Public | Serve uploaded product images and avatars |
| POST | `/api/auth/register` | Public | Register a `USER` account; returns `{ user, token }` |
| POST | `/api/auth/login` | Public | Email and password login; returns `{ user, token }` |
| GET | `/api/auth/me` | Bearer | Get the currently authenticated user |
| GET | `/api/auth/webauthn/register/options` | Bearer | Passkey registration options; returns `{ challengeId, options }` |
| POST | `/api/auth/webauthn/register/verify` | Bearer | Verify and store a passkey using `{ challengeId, response }` |
| GET | `/api/auth/webauthn/login/options` | Public | Passkey login options with optional `?email=` query parameter |
| POST | `/api/auth/webauthn/login/verify` | Public | Verify a passkey; returns `{ user, token }` |
| GET | `/api/products` | USER or ADMIN | List products using `search`, `sort`, `page`, `limit`; returns `{ products, meta }` |
| GET | `/api/products/scan/:barcode` | USER or ADMIN | Look up a product by barcode |
| GET | `/api/products/:id` | USER or ADMIN | Get a product by ID |
| POST | `/api/products` | ADMIN | Create a product; `name` and `sku` are required, while `barcode`, `qty`, `reorderLevel`, `costPrice`, `sellingPrice`, and `imageUrl` are optional |
| PATCH | `/api/products/:id` | ADMIN | Update product fields |
| DELETE | `/api/products/:id` | ADMIN | Delete a product, cascade its movements, and remove its image |
| POST | `/api/products/images` | ADMIN | Upload a product image in `multipart/form-data` field `image`; returns `{ imageUrl }` |
| POST | `/api/products/:id/image` | ADMIN | Upload and attach an image to a product |
| GET | `/api/movements` | USER or ADMIN | List stock movements using `productId`, `action`, `sort`, `page`, `limit` |
| POST | `/api/movements` | USER or ADMIN | Record a movement with `productId`, `action` of `in` or `out`, `quantity`, and optional `note` |
| GET | `/api/movements/:id` | USER or ADMIN | Get a movement by ID |
| GET | `/api/users` | ADMIN | List users |
| PUT | `/api/users/:id/role` | ADMIN | Update a user's role to `ADMIN` or `USER` |
| POST | `/api/users/me/avatar` | USER or ADMIN | Upload a profile picture in field `avatar`; JPEG, PNG, or WebP up to 2 MB |
| DELETE | `/api/users/me/avatar` | USER or ADMIN | Clear the profile picture and remove the stored file |

### Roles and creating an admin

Roles are `ADMIN` or `USER`, with `USER` as the default. Roles are resolved from the database on every authenticated request, so the JWT role claim cannot be forged. No demo accounts are seeded. Register a user, then promote them:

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

On Windows, use PowerShell `Invoke-RestMethod` or `curl.exe` for the same requests.

## Architecture

`routes → middleware → controllers → services → Prisma`, with rate limiting, JWT authentication, role checks, Zod validation, and file upload handled in middleware. Stock changes are applied in a transaction so movement records and product quantities stay in sync; `out` movements beyond available stock return `400 INSUFFICIENT_STOCK`. Password hashes are never returned, and errors are normalized by a central handler.

For production, set a strong `JWT_SECRET`, restrict `CORS_ORIGIN`, point `WEBAUTHN_ORIGIN` at the exact HTTPS frontend origin, run `npm run migrate:deploy`, and use `NODE_ENV=production`. SQLite is file-based and suited to a single instance; switch the Prisma datasource to PostgreSQL for horizontal scaling.
