# SevaLink

Sri Lanka's on-demand local services marketplace connecting households with NIC-verified tradespeople (electricians, plumbers, carpenters, cleaners, AC technicians, and more) for quoted, milestone-tracked home jobs, overseen by an operations admin desk.

## Repository Structure

| Directory | Stack | Purpose |
|---|---|---|
| [`sevalink-backend/`](sevalink-backend/) | Java 17, Spring Boot 3.2.5, PostgreSQL 18, JWT | REST API, worker KYC verification, Haversine search, quotations, job timeline, chat, notifications, analytics |
| [`sevalink-app/`](sevalink-app/) | Flutter (Dart 3.10), Riverpod 3, GoRouter, Dio | Unified mobile application for both **Client** and **Worker** roles |
| [`sevalink-admin/`](sevalink-admin/) | React 19, Vite 8, Tailwind CSS v4, Recharts, Lucide | Web operations dashboard for KYC verification, user/job moderation, dispute resolution, and analytics |
| [`docs/`](docs/) | Markdown | Modular technical documentation (architecture, API, design system, app, admin, testing) |

## Documentation

Read only what you need from the linked documentation hub:

- [Documentation Index](docs/README.md) — quick navigation across all guides
- [System Architecture](docs/architecture.md) — monorepo data flow, ER schema, auth & job lifecycle
- [Unified Design System](docs/design-system.md) — SevaLink visual identity, color tokens, typography, spacing, and motion rules across Mobile & Admin
- [Backend API Reference](docs/backend-api.md) — Spring Boot modules, REST endpoints, roles, and environment variables
- [Flutter Mobile App](docs/flutter-app.md) — Riverpod state, GoRouter routes, Client/Worker modules, and shared UI kit
- [Admin Panel](docs/admin-panel.md) — React modular layout, pages, and API client
- [Testing & Local Setup](docs/testing-and-deployment.md) — running builds, linters, unit/widget tests, and local services

## Quick Start

### Prerequisites
- Java 17+, Maven Wrapper (`mvnw` / `mvnw.cmd`)
- PostgreSQL 18 (local database `sevalink_db`)
- Node.js 18+ & npm
- Flutter 3.x (Dart SDK `^3.10.7`)

### 1. Backend API
```bash
cd sevalink-backend
cp .env.example .env   # fill in PostgreSQL, JWT_SECRET, and SMTP values
./mvnw spring-boot:run
```

### 2. Admin Panel
```bash
cd sevalink-admin
npm install
npm run dev
```

### 3. Flutter Mobile App
```bash
cd sevalink-app
flutter pub get
flutter run
```

See [docs/testing-and-deployment.md](docs/testing-and-deployment.md) for full configuration and test commands.
