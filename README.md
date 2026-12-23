# StockFlow — Inventory Management System

StockFlow is a full-stack inventory management system with a Node.js and Express REST API backed by SQLite and Prisma, and a cross-platform Flutter client. It supports product management, stock movement tracking, role-based access control, JWT authentication, and optional WebAuthn passkey login.

[Team & Roles](#team--roles) · [Quick Start](#quick-start) · [Project Structure](#project-structure) · [API Overview](#api-overview) · [Roles](#roles) · [Presentation](#presentation)

## Team & Roles

| Name | Role | Email |
| --- | --- | --- |
| NSUBUGA FARID | Project Lead / Full-stack | nsubugafarid8@gmail.com |
| BUSULWA HUNAIFI | Backend Developer | hunaifibusuulwa99@gmail.com |
| NAMUSUBO ATIKA | Frontend Developer | namusuboatika21@gmail.com |

## Quick Start

Prerequisites for local runs: Node.js 20+ with npm and the Flutter SDK. The launcher installs dependencies, creates `.env` from `.env.example` if needed, prepares the SQLite database, starts the API on port 3001, waits for the health check, and then launches the Flutter web app.

### Local — Linux / macOS

```bash
./run_all.sh
```

### Local — Windows

```bat
run_all.bat
```

### Cloud — GitHub Codespaces

1. On GitHub, select **Code → Codespaces → Create codespace on main**.
2. Wait for setup to finish (Node.js 20 and Flutter are installed automatically).
3. Run `./run_all.sh` in the Codespace terminal.

Ports 3001 and 8080 are forwarded automatically. Press `Ctrl+C` to stop both services.

| Service | URL |
| --- | --- |
| Web app | http://127.0.0.1:8080 or the forwarded Codespaces URL |
| Backend health check | http://localhost:3001/health (or the forwarded port 3001 URL + `/health`) |

For manual setup, environment variables, Prisma commands, and the full endpoint list, see the sub-READMEs below.

## Project Structure

- [./backend/](./backend/) — Node.js and Express API with Prisma and SQLite → [backend/README.md](./backend/README.md)
- [./frontend/](./frontend/) — Flutter client for web, Android, iOS, and desktop → [frontend/README.md](./frontend/README.md)
- [./StockFlow_Presentation.pptx](./StockFlow_Presentation.pptx) — project presentation deck

## API Overview

The API is served at `http://localhost:3001`. Main endpoints:

| Endpoint | Description |
| --- | --- |
| `/api/auth/login` | Authenticate a user and return a JWT |
| `/api/auth/register` | Register a new user account |
| `/api/auth/me` | Get the currently authenticated user |
| `/api/products` | List, create, update, and delete products |
| `/api/movements` | Record and retrieve stock movements |
| `/health` | Health check endpoint |

See the [full API endpoints table](./backend/README.md#api-endpoints) for all methods, roles, WebAuthn routes, uploads, and request details.

## Roles

- **ADMIN:** Full access to products, stock movements, user and role management, and all CRUD operations.
- **USER:** Browse products and view stock information, limited to non-administrative actions.

Roles are enforced server-side by middleware using the authenticated user's role claim, `ADMIN` or `USER`.

## Presentation

- [StockFlow_Presentation.pptx](./StockFlow_Presentation.pptx) — defense presentation slides
- [PROJECT_REPORT.md](./PROJECT_REPORT.md) — full system report

## Commit Convention

All commits follow `git commit --author="NAME <email>" -m "type: description"`.

## License

This project is provided for academic and demonstration purposes only.
