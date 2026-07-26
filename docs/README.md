# SevaLink Documentation Hub

Modular documentation for the SevaLink monorepo. Each document is self-contained and scoped to one domain so contributors and agents can read only the relevant slice without scanning the entire repository.

## Guides

| Document | Covers |
|---|---|
| [System Architecture](architecture.md) | Monorepo layout, data flow, ER diagram, JWT auth, and 8-step job lifecycle |
| [Unified Design System](design-system.md) | Brand direction, Vermilion-Terracotta & Warm Stone tokens, typography, spacing, icons, motion rules for Flutter and Admin |
| [Backend API Reference](backend-api.md) | Spring Boot packages, REST endpoints by controller, role matrix, environment variables |
| [Flutter Mobile App](flutter-app.md) | Riverpod 3 providers, GoRouter routing table, Client & Worker flows, shared UI kit |
| [Admin Panel](admin-panel.md) | React 19 + Vite 8 + Tailwind v4 modular structure, pages, components, and API client |
| [Testing & Local Setup](testing-and-deployment.md) | Prerequisites, environment configuration, lint/build/test commands, troubleshooting |

## Quick Links
- Root overview: [`README.md`](../README.md)
- Backend environment template: [`sevalink-backend/.env.example`](../sevalink-backend/.env.example)
- Flutter theme tokens: [`sevalink-app/lib/core/themes/app_theme.dart`](../sevalink-app/lib/core/themes/app_theme.dart)
- Admin theme tokens: [`sevalink-admin/src/index.css`](../sevalink-admin/src/index.css)
