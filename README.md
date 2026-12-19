# StockFlow — Inventory Management System

StockFlow is a full-stack inventory management system with a Node.js/Express REST API backed by SQLite + Prisma, and a cross-platform Flutter client. It supports product management, stock movement tracking, role-based access control, JWT authentication, and optional biometric (WebAuthn) login.

## Team & Roles

| Name | Role | Email |
| --- | --- | --- |
| NSUBUGA FARID | Project Lead / Full-stack | nsubugafarid8@gmail.com |
| BUSULWA HUNAIFI | Backend Developer | hunaifibusuulwa99@gmail.com |
| NAMUSUBO ATIKA | Frontend Developer | namusuboatika21@gmail.com |

## Tech Stack

- **Frontend:** Flutter (Dart) — cross-platform mobile, web, and desktop client
- **Backend:** Node.js 20+, Express.js 5
- **Database:** SQLite with Prisma ORM
- **Authentication:** JWT (JSON Web Tokens), with optional WebAuthn/biometric login
- **API Base URL:** http://localhost:3001

## Project Structure

```
StockFlow/
├── backend/
│   ├── prisma/
│   │   ├── migrations/
│   │   ├── schema.prisma
│   │   ├── seed.js
│   │   └── promote-admin.js
│   ├── src/
│   │   ├── config/
│   │   ├── controllers/
│   │   ├── middleware/
│   │   ├── routes/
│   │   ├── services/
│   │   ├── utils/
│   │   ├── validators/
│   │   ├── app.js
│   │   └── server.js
│   ├── tests/
│   ├── uploads/
│   ├── .env.example
│   ├── eslint.config.js
│   ├── jest.config.js
│   └── package.json
├── frontend/
│   ├── android/
│   ├── ios/
│   ├── linux/
│   ├── macos/
│   ├── web/
│   ├── windows/
│   ├── lib/
│   │   ├── screens/
│   │   ├── widgets/
│   │   │   └── common/
│   │   ├── api_service.dart
│   │   └── main.dart
│   ├── test/
│   ├── analysis_options.yaml
│   ├── pubspec.yaml
│   └── README.md
├── .gitignore
├── AGENTS.md
├── DEFENSE_PREP.md
├── PROJECT_REPORT.md
└── README.md
```

## Getting Started

### Prerequisites

- Git
- Node.js 20 or newer (with npm)
- Flutter SDK (with Dart)
- A SQLite-compatible environment (Prisma manages the database file locally)

### Clone the repository

`git clone https://github.com/nsubuga12-farid/Stock_flow-.git`

### Backend setup

`cd backend && npm install && npm run dev`

The API will be available at `http://localhost:3001`.

### Frontend setup

`cd ../frontend && flutter pub get && flutter run`

## API Overview

| Endpoint | Description |
| --- | --- |
| `/api/auth/login` | Authenticate a user and return a JWT |
| `/api/auth/register` | Register a new user account |
| `/api/auth/me` | Get the currently authenticated user |
| `/api/products` | List, create, update, and delete products |
| `/api/movements` | Record and retrieve stock movements |
| `/health` | Health check endpoint |

## Roles & Permissions

- **ADMIN:** Full access — can manage products, record stock movements, manage users, and perform all CRUD operations.
- **USER:** Standard access — can browse products and view stock information, with permissions limited to non-administrative actions.

Roles are enforced server-side via middleware using the JWT subject's role claim (`ADMIN` or `USER`).

## Commit Convention

All commits follow the format: `git commit --author="NAME <email>" -m "type: description"`

Example: `git commit --author="BUSULWA HUNAIFI <hunaifibusuulwa99@gmail.com>" -m "docs: add project README"`

## License

This project is provided for academic and demonstration purposes only.
