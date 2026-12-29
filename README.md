# School ERP with Role-Based Access Control

Flutter web app + FastAPI REST API + PostgreSQL (Neon).

## Architecture
    Flutter (GitHub Pages) --HTTPS/JSON, Bearer JWT--> FastAPI (Render) --SQLAlchemy--> PostgreSQL (Neon)

## Authentication and RBAC
1. `POST /auth/login` verifies the bcrypt hash and returns a JWT valid for 8 hours.
2. Each request sends the token. The user's role and active status are read from the database, so changes apply immediately.
3. `require(role)` guards every protected route. Teachers are also limited to students in their own classes, and students' data is selected by the token's user ID.

| Role | Endpoints | Can do |
|---|---|---|
| Admin | `/admin/*` | Manage users and classes, view totals |
| Teacher | `/teacher/*` | View own classes, record marks and attendance |
| Student | `/student/dashboard` | View own profile, marks and attendance |

## Database
- `users` (id, name, email unique, password_hash, role, is_active, class_id -> classes)
- `classes` (id, name unique, teacher_id -> users)
- `marks` (id, student_id -> users, subject, score 0-100; unique per student and subject)
- `attendance` (id, student_id -> users, date, present; unique per student and date)

Tables are created on startup.

## Run locally
    cd backend
    pip install -r requirements-dev.txt
    # set the variables listed in .env.example
    uvicorn app.main:app --reload      # API docs at http://localhost:8000/docs

    cd frontend
    flutter create --platforms web --project-name school_erp .
    flutter run -d chrome --web-port 5000 --dart-define=API_URL=http://localhost:8000
    # set CORS_ORIGINS=http://localhost:5000 on the backend

Tests (use a throwaway database, its tables are dropped):
`TEST_DATABASE_URL=postgresql://... python -m pytest`

## Deploy
1. **Neon:** create a project and copy the connection string.
2. **Render:** New > Blueprint > this repo. Fill in the variables. `CORS_ORIGINS` is `https://<user>.github.io` (no path).
3. **GitHub:** Settings > Pages > Source: GitHub Actions. Settings > Secrets and variables > Actions > Variables: add `API_URL` (the Render URL). Run the workflow.

## Demo accounts
`teacher@school.com` and `student@school.com` are created when `DEMO_PASSWORD` is set.

## Limitations and next steps
- No login rate limiting or refresh tokens.
- The web token is kept in browser local storage.
- Schema changes would need migrations (Alembic).
- One teacher per class.
