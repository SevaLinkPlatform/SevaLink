# SevaLink Flutter Mobile App (`sevalink-app`)

Single Flutter codebase serving both **Client** and **Worker** roles on Android & iOS.

## 1. Architecture

- **State Management:** `flutter_riverpod` (`^3.3.1`) — `NotifierProvider`, `AsyncNotifierProvider`, and `FutureProvider.family`.
- **Routing:** `go_router` (`^17.2.3`) with `RouterNotifier` reacting to `authProvider` (`lib/app/router.dart`). Client top-level tabs (`/client/home`, `/client/jobs`, `/client/chat`, `/client/profile`) share a persistent `StatefulShellRoute.indexedStack` inside `ClientShellScreen` with a live unread chat badge and concentric floating `SevaBottomNavBar`.
- **Assets & Media:** Bundled offline `DMSans` & `JetBrainsMono` TTF fonts (`assets/fonts/`), `flutter_svg` (`^2.0.17`) rendering 8 PickMe-style brand-paletted trade icons (`assets/icons/trades/`) and 5 Storyset-style spot illustrations (`assets/illustrations/`).
- **Networking:** `DioClient` + `TokenInterceptor` (`flutter_secure_storage`) in `lib/core/network/`.
- **Theme:** `AppTheme.lightTheme` & `AppTheme.darkTheme` (`lib/core/themes/app_theme.dart`) backed by `SevaLinkColors` theme extension and persisted via `themeProvider` (`SharedPreferences`).

## 2. Routing Map

| Path | Screen | Role |
|---|---|---|
| `/` | `SplashScreen` | Shared |
| `/auth/role-selection`, `/auth/login`, `/auth/signup`, `/auth/forgot-password`, `/auth/reset-password`, `/auth/reset-success` | Auth flow screens | Public |
| `/client/home` | `ClientDashboardScreen` | Client |
| `/client/jobs`, `/client/jobs/post`, `/client/jobs/:jobId/quotes`, `/client/quote-details`, `/client/jobs/:jobId/timeline` | Client job lifecycle | Client |
| `/client/worker/:workerId` | `PublicWorkerProfileScreen` | Client |
| `/client/chat`, `/client/chat/:userId` | `ChatListScreen`, `ChatScreen` | Client |
| `/client/profile`, `/client/edit-profile` | `ClientProfileScreen`, `EditClientProfileScreen` | Client |
| `/worker/home` | `WorkerHomeScreen` (4 tabs + onboarding gate) | Worker |
| `/worker/job-details`, `/worker/send-quote`, `/worker/jobs/:jobId/timeline` | Worker bidding & live tracking | Worker |
| `/worker/chat`, `/worker/chat/:userId` | `ChatListScreen`, `ChatScreen` | Worker |
| `/worker/profile` | `WorkerProfileScreen` | Worker |

## 3. Shared UI Kit (`lib/shared/widgets/`)

All Client, Worker, and Auth screens share one consistent component library aligned with [`docs/design-system.md`](design-system.md):

| Widget | Purpose |
|---|---|
| `SevaAppBar` | Consistent top bar with optional subtitle, back button, and actions |
| `SevaCanopyHeader` | Dark `#1C1917` architectural blueprint-grid canopy with greeting, location picker pill, bell badge, `headerExtra`, and overlapping bottom slot |
| `SevaBottomNavBar` | Concentric floating capsule dock (`StadiumBorder`, `AnimatedAlign` `220ms` sliding pill, live unread badge, `MainAxisSize.min`) |
| `SevaTradeCatalog` / `SevaTradeTile` | Canonical 8-trade SVG catalog + backend ID resolver and single-surface `18px` squircle tile |
| `SevaIllustration` | Brand-paletted Storyset-style SVG spot illustrations (`onsiteWork`, `workerUnavailable`, `roleCustomer`, `roleSpecialist`, `emptyRequests`) |
| `SevaHoldButton` | Continuous `850ms` press-and-hold confirmation button with horizontal progress fill and haptic feedback |
| `SevaCard` | Surface card with `14px` radius, `1px` warm-stone hairline, and dark-mode support |
| `SevaStatusBadge` | Semantic pill (`6px` radius) for job/worker/quote statuses |
| `SevaAvatar` | Network avatar with `ApiEndpoints.rewriteImageUrl`, initials fallback, and verified mark |
| `SevaButton` | Primary terracotta, secondary raised, and ghost buttons with `SevaTapScale` press feedback |
| `SevaTextField` | Unified labeled input field with focus hairline |
| `SevaTapScale` | Subtle `0.98` ease-out tap feedback wrapper for interactive cards and tiles |
| `SevaSkeleton` | Calm neutral loading placeholder (no aggressive pulse/shimmer) |
| `SevaEmptyState` | Consistent empty and error states with optional retry action |

## 4. Environment / Base URL

Configured in `lib/core/constants/api_endpoints.dart`:
- `ConnectionMode.emulator` -> `http://10.0.2.2:8080/api`
- `ConnectionMode.wifi` -> local LAN IP (`http://<LAN_IP>:8080/api`)

---
Related: [Unified Design System](design-system.md) · [Backend API Reference](backend-api.md)
