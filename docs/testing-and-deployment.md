# Testing, Verification & Local Setup

## 1. Local Environment Checklist

1. **PostgreSQL 18** running locally with database `sevalink_db`.
2. **`sevalink-backend/.env`** copied from `sevalink-backend/.env.example` with valid DB credentials, `JWT_SECRET` (64+ chars), and optional Gmail SMTP credentials.
3. **Java 17+**, **Node.js 18+**, and **Flutter 3.x** available on `PATH`.

## 2. Running All Three Modules

### Backend (`:8080`)
```bash
cd sevalink-backend
./mvnw spring-boot:run          # Linux/macOS
.\mvnw.cmd spring-boot:run      # Windows PowerShell
```

### Admin Panel (`:5173`)
```bash
cd sevalink-admin
npm install
npm run dev
```

### Flutter App
```bash
cd sevalink-app
flutter pub get
flutter run
```

## 3. Automated Checks & Test Commands

### Backend (Maven / JUnit 5 + Mockito)
```bash
cd sevalink-backend
# Compile main + test sources
.\mvnw.cmd test-compile
# Run unit tests (no DB required)
.\mvnw.cmd test -Dtest="*ServiceTest"
# Run full suite (requires local PostgreSQL matching .env)
.\mvnw.cmd test
```

### Admin Panel (ESLint + Vite Build)
```bash
cd sevalink-admin
npm run lint
npm run build
```

### Flutter App (Static Analysis + Widget/Unit Tests)
```bash
cd sevalink-app
flutter analyze    # Verified: 0 issues
flutter test       # Verified: 6/6 theme & UI kit tests passing
```

## 4. Common Troubleshooting

- **Backend `SevalinkBackendApplicationTests` fails:** Ensure PostgreSQL is running and `sevalink-backend/.env` matches your local credentials, or run unit tests via `-Dtest="*ServiceTest"`.
- **Flutter Android emulator cannot reach backend:** Verify `ConnectionMode.emulator` (`10.0.2.2:8080`) in `lib/core/constants/api_endpoints.dart`.
- **Admin CORS or 401 errors:** Verify `VITE_API_BASE` points to `http://localhost:8080` and log in with an `ADMIN` account seeded by `DataSeeder`.
