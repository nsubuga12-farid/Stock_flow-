# StockFlow — Inventory Management System

StockFlow is a full-stack inventory management system with a Node.js/Express REST API backed by SQLite + Prisma, and a cross-platform Flutter client. It supports product management, stock movement tracking, role-based access control, JWT authentication, and optional passkey (WebAuthn) login.

[Team & Roles](#team--roles) · [Quick Start](#quick-start-run-everything-at-once) · [Project Structure](#project-structure) · [API Overview](#api-overview) · [Roles](#roles) · [Presentation](#presentation)

## Team & Roles

| Name | Role | Email |
| --- | --- | --- |
| NSUBUGA FARID | Project Lead / Full-stack | nsubugafarid8@gmail.com |
| BUSULWA HUNAIFI | Backend Developer | hunaifibusuulwa99@gmail.com |
| NAMUSUBO ATIKA | Frontend Developer | namusuboatika21@gmail.com |

## Quick Start (Run Everything at Once)

Prerequisites: **Node.js 20+** (with npm) and the **Flutter SDK**.

```bash
./run_all.sh
```

The script installs backend dependencies, starts the API on port `3001`, waits until `http://localhost:3001/health` responds, and then launches the Flutter web app. Press `Ctrl+C` to stop both services.

| Service | URL |
| --- | --- |
| Web app | http://127.0.0.1:8080 |
| Backend health check | http://localhost:3001/health |

For manual setup, environment variables, Prisma commands, and the full endpoint list, see the sub-READMEs below.

## Project Structure

- [./backend/](./backend/) — Node.js/Express API with Prisma + SQLite → [backend/README.md](./backend/README.md)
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

See the [full API endpoints table](./backend/README.md#api-endpoints) in `backend/README.md` for all methods, roles, WebAuthn routes, uploads, and request details.

## Roles

- **ADMIN:** Full access — can manage products, record stock movements, manage users and roles, and perform all CRUD operations.
- **USER:** Standard access — can browse products and view stock information, with permissions limited to non-administrative actions.

Roles are enforced server-side via middleware using the JWT subject's role claim (`ADMIN` or `USER`).

## Presentation

- [StockFlow_Presentation.pptx](./StockFlow_Presentation.pptx) — defense presentation slides
- [PROJECT_REPORT.md](./PROJECT_REPORT.md) — full system report

## Commit Convention

All commits follow `git commit --author="NAME <email>" -m "type: description"`.

## License

This project is provided for academic and demonstration purposes only.
