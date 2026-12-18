# StockFlow — Team, Roles & Defense Rules

## Team
| Name | Role | Email | GitHub | Main Q&A Load |
|------|------|-------|--------|----------------|
| NSUBUGA FARID | System Analyst + Backend Core Lead | nsubugafarid8@gmail.com | nsubuga12-farid | Architecture, DB, Auth, Core logic, Integration |
| BUSULWA HUNAIFI | Backend CRUD Support | hunaifibusuulwa99@gmail.com | hunaifibusuulwa99-commits | Simple CRUD endpoints, validation, testing |
| NAMUSUBO ATIKA | Frontend Developer | namusuboatika21@gmail.com | namusuboatika21-del | UI pages, forms, API calls, styling |

## Folder Ownership
- Docs / architecture (`PROJECT_REPORT.md`, `DEFENSE_PREP.md`) -> Farid
- `backend/` core (auth, db, transactions, config, entrypoint) -> Farid
- `backend/` simple CRUD routes + tests -> Hunaifi
- `frontend/` -> Atika

## Commit Convention
git commit --author="NAME <email>" -m "type(scope): description"

## OpenCode Agents
- @system-analyst  -> Farid (planning, API contracts, defense prep)
- @backend-core    -> Farid (auth, DB, transactions, integration)
- @backend-crud    -> Hunaifi (simple endpoints, validation, tests)
- @frontend-dev    -> Atika (pages, components, API calls, styling)

## Communication Rules
1. Farid answers deep technical defense questions.
2. For Hunaifi and Atika, explain in simple, non-coding language.
3. Frontend never edits backend; Backend CRUD never changes auth/DB schema.
