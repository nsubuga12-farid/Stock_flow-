# StockFlow — Defense Preparation

## 1. Tech Stack
- Backend: Node.js 20+, Express 5, Prisma 6.19.3 + SQLite, JWT, bcrypt, Zod, Multer, WebAuthn (passkeys)
- Frontend: Flutter/Dart, http, shared_preferences

## 2. Architecture (Farid)
routes -> middleware (rate limit, JWT, role check, Zod, upload) -> controllers -> services -> Prisma
All API responses: { success, data } or { success, error: { code, message, details? } }
Stock changes are transactional: movement record + product qty written together; out-movement exceeding stock returns 400 INSUFFICIENT_STOCK.

## 3. Database Models (Farid)
- User: id, name, email unique, password(bcrypt), avatarUrl, role ADMIN/USER
- WebAuthnCredential: credentialID, publicKey, counter, transports, deviceType, backedUp
- WebAuthnChallenge: single-use challenge with expiry
- Product: name, sku unique, barcode, qty, reorderLevel, costPrice, sellingPrice, imageUrl
- StockMovement: productId (cascade), action in/out, quantity, note, createdAt

## 4. Auth (Farid)
- Password login: bcrypt cost 12, JWT with issuer/audience, dummy hash comparison for unknown emails
- Role resolved from DB on every authenticated request (cannot be forged in JWT)
- WebAuthn: options -> verify -> stored credential; challenge expires (default 5 min), single-use; signature counter updated after login

## 5. Products & Movements (Hunaifi explains simple CRUD; Farid explains transactions)
- GET /api/products (search, sort, page, limit)
- GET /api/products/scan/:barcode
- POST/PATCH/DELETE /api/products (ADMIN only; duplicate SKU -> 409)
- Image upload: POST /api/products/images and /api/products/:id/image (ADMIN only)
- Movements: GET /api/movements, POST /api/movements, GET /api/movements/:id
- Allowed actions: in (increase qty), out (decrease qty, reject if insufficient)

## 6. Frontend (Atika)
- main.dart entry; api_service.dart handles HTTP calls; inventory_controller.dart manages state
- Screens: login, settings, admin screens, product dialogs, add product dialog, voice assistant, biometrics
- SharedPreferences stores tokens/preferences

## 7. Likely Examiner Questions
Q1 (Farid): How do you prevent negative stock?
A: In movement.service.js, the out action checks available qty inside a Prisma transaction; if qty > product.qty it throws 400 INSUFFICIENT_STOCK, otherwise product.qty and StockMovement are written together atomically.

Q2 (Farid): How is the role enforced?
A: Role is stored on User in DB, read on every authenticated request by auth middleware; JWT only carries identity. Admin-only routes reject non-admin with 403 FORBIDDEN.

Q3 (Farid): How are passwords stored?
A: bcrypt hash with cost 12; plaintext never stored or returned; unknown emails compare against a dummy hash to avoid timing leaks.

Q4 (Farid): How do passkeys work?
A: WebAuthn options endpoint issues a challenge (stored, single-use, TTL 5 min). Browser authenticator signs it; verify endpoint checks signature against stored public key, updates signature counter, then issues the same JWT as password login.

Q5 (Hunaifi): What does the product controller do?
A: It handles list/search/sort/pagination, get by id or barcode, create/update/delete (admin only), and image upload routes; validation is done with Zod validators before calling the service.

Q6 (Atika): How does the Flutter app talk to the backend?
A: api_service.dart sends HTTP requests to STOCKFLOW_API_URL (default http://localhost:3000), attaches the Bearer token from SharedPreferences, and updates inventory_controller state; UI screens rebuild from that state.
