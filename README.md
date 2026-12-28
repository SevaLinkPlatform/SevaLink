# SevaLink

Sri Lanka's on-demand local services marketplace connecting households with NIC-verified tradespeople (electricians, plumbers, carpenters, cleaners, AC technicians, and more) for quoted, milestone-tracked home jobs — backed by a Spring Boot REST API and a React operations admin desk.

<p align="left">
  <a href="https://github.com/SevaLinkPlatform/SevaLink/releases/latest">
    <img src="https://img.shields.io/badge/Download-SevaLink.apk-EA580C?style=for-the-badge&logo=android&logoColor=white" alt="Download SevaLink APK" />
  </a>
  <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Spring%20Boot-3.2.5-6DB33F?style=for-the-badge&logo=springboot&logoColor=white" alt="Spring Boot" />
  <img src="https://img.shields.io/badge/React-19-141518?style=for-the-badge&logo=react&logoColor=61DAFB" alt="React" />
</p>

## Mobile App Preview

Real Android screenshots from **SevaLink** showing both **Client** and **Specialist** flows across light and dark themes:

| Onboarding | Client Home (Light) | Client Home (Dark) | Location Picker |
|---|---|---|---|
| <img src="docs/screenshots/onboarding.png" width="190" alt="Onboarding role selection" /> | <img src="docs/screenshots/client-home-light.png" width="190" alt="Client home light mode" /> | <img src="docs/screenshots/client-home-dark.png" width="190" alt="Client home dark mode" /> | <img src="docs/screenshots/map-picker.png" width="190" alt="Google Maps location picker" /> |

| Job Timeline | Worker Dashboard | Job Details | Send Quote |
|---|---|---|---|
| <img src="docs/screenshots/job-timeline.png" width="190" alt="Client job milestone timeline" /> | <img src="docs/screenshots/worker-dashboard.png" width="190" alt="Worker dashboard dark mode" /> | <img src="docs/screenshots/worker-job-detail.png" width="190" alt="Worker job details map" /> | <img src="docs/screenshots/worker-send-quote.png" width="190" alt="Worker send quote screen" /> |

## Try SevaLink on Android

1. Download **`SevaLink.apk`** from the [latest GitHub Release](https://github.com/SevaLinkPlatform/SevaLink/releases/latest).
2. Install it on your Android device (allow unknown sources if prompted).
3. Sign up as a **Client** or **Specialist** and explore jobs, quotes, map pins, and live milestones.

> *Note: This showcase build uses a sleeping cloud backend, so the very first request after idle time may take ~15–30 seconds to wake up.*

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
