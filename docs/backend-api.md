# SevaLink Backend API Reference (`sevalink-backend`)

## 1. Stack & Configuration

- **Framework:** Spring Boot `3.2.5`, Java `17`, Maven Wrapper (`mvnw` / `mvnw.cmd`)
- **Database:** PostgreSQL `18` via Spring Data JPA / Hibernate
- **Security:** Spring Security + `jjwt` `0.12.6` (HS512 stateless JWT, BCrypt passwords)
- **Mail & Files:** `spring-boot-starter-mail` (Gmail SMTP), local upload storage served at `/api/public/uploads/**`
- **Environment Variables** (see [`.env.example`](../sevalink-backend/.env.example)):
  - `SPRING_DATASOURCE_URL`, `SPRING_DATASOURCE_USERNAME`, `SPRING_DATASOURCE_PASSWORD`
  - `JWT_SECRET` (minimum 64 characters for HS512)
  - `SPRING_MAIL_USERNAME`, `SPRING_MAIL_PASSWORD`
  - `GOOGLE_MAPS_API_KEY`, `FIREBASE_CONFIG_PATH`

## 2. Package Structure

| Package (`com.sevalink.sevalinkbackend.*`) | Responsibility |
|---|---|
| `(root)` | `SevalinkBackendApplication`, `EnvLoader` (`.env` loader), `DataSeeder` |
| `.config` | `CorsConfig` (CORS patterns), `WebConfig` (static `/api/public/uploads/**` handler) |
| `.controller` | 13 `@RestController` classes under `/api/**` |
| `.dto` | Request/response DTOs and `ApiResponse<T>` wrapper |
| `.model` | 10 JPA entities + `UserRole` and `WorkerStatus` enums |
| `.repository` | 11 Spring Data repositories including Haversine distance queries |
| `.security` | `SecurityConfig`, `JwtTokenProvider`, `JwtAuthenticationFilter`, `CustomUserDetailsService` |
| `.service` | 13 `@Service` classes for business logic, mail alerts, and file storage |

## 3. REST Endpoints

### Authentication (`/api/auth`) — Public except `/me`
| Method | Path | Purpose |
|---|---|---|
| `POST` | `/api/auth/register` | Register `CLIENT` or `WORKER` (`ADMIN` self-registration is blocked) |
| `POST` | `/api/auth/login` | Authenticate by email/phone and receive access + refresh JWTs |
| `POST` | `/api/auth/refresh` | Issue fresh access token from refresh token |
| `POST` | `/api/auth/forgot-password` | Email 6-digit password reset PIN (5-min expiry, 1-min cooldown) |
| `POST` | `/api/auth/reset-password` | Verify PIN and update password |
| `POST` | `/api/auth/logout` | Client logout acknowledgement |
| `GET` / `PUT` | `/api/auth/me` | Fetch or update current authenticated user profile & password |

### Client (`/api/client`) — `ROLE_CLIENT`
| Method | Path | Purpose |
|---|---|---|
| `GET` | `/api/client/dashboard` | Top 10 verified available specialists (`?lat=&lng=` optional for Haversine `distanceKm`, plus `rateType`, `location`, coords) |
| `GET` / `PUT` | `/api/client/profile` | Read/update client profile |
| `POST` | `/api/client/profile/image` | Upload client profile avatar |

### Workers (`/api/workers`) — Authenticated (`ADMIN` required for KYC & admin list)
| Method | Path | Auth | Purpose |
|---|---|---|---|
| `GET` | `/api/workers/me` | `WORKER` | Current worker profile (includes `rateType`, `location`, coords, `hourlyRate`, category) |
| `GET` | `/api/workers/me/cockpit` | `WORKER` | Specialist dashboard cockpit: `todayEarnings`, `monthEarnings`, 7-day `weeklyEarnings`, KYC status, and active assignment |
| `GET` | `/api/workers`, `/search`, `/available`, `/{id}` | Authenticated | Browse/view verified workers |
| `GET` | `/api/workers/admin` | `ROLE_ADMIN` | Full worker roster including pending/rejected |
| `PUT` | `/api/workers/{id}/verify` | `ROLE_ADMIN` | Verify worker with NIC + police report multipart upload |
| `PUT` | `/api/workers/{id}/reject` | `ROLE_ADMIN` | Reject worker with reason |
| `PUT` | `/api/workers/{id}/status` | `ROLE_ADMIN` | Update worker verification status |
| `PUT` | `/api/workers/{id}/availability`, `/profile`, `/location` | Authenticated | Worker availability toggle, profile edit (`rateType`), GPS + `?location=` label update |
| `POST` | `/api/workers/{id}/profile/image` | Authenticated | Upload worker avatar |

### Jobs (`/api/jobs`) — Authenticated (`ADMIN` for `/admin`)
| Method | Path | Purpose |
|---|---|---|
| `POST` | `/api/jobs` | Create new job post (supports optional `invitedWorkerId` direct notification) |
| `POST` | `/api/jobs/upload-photo` | Multipart photo upload returning `fileName` and `/api/public/uploads/...` URL |
| `GET` | `/api/jobs`, `/feed`, `/nearby`, `/feed/nearby`, `/nearby/category` | Browse open jobs & Haversine nearby feeds |
| `GET` | `/api/jobs/admin` | Admin job list (`ROLE_ADMIN`) |
| `GET` | `/api/jobs/detail/{id}`, `/detail/{id}/timeline`, `/{id}/assigned-worker` | Job details, timeline milestones, assigned worker |
| `GET` | `/api/jobs/client/{clientId}`, `/stats`, `/with-quotes` | Client's jobs, status counts, and enriched quote/timeline previews (`lowestQuotePrice`, avatars, `agreedPrice`, `latestTimelineStatus`) |
| `PUT` | `/api/jobs/{id}`, `/{id}/cancel`, `/detail/{id}/timeline` | Edit job, cancel job, advance milestone |
| `POST` | `/api/jobs/{id}/confirm-payment`, `/{id}/complaint` | Dual payment confirmation and dispute filing |
| `DELETE` | `/api/jobs/{id}` | Soft-delete job (`DELETED`) |

### Categories, Quotations, Chat, Notifications, Reviews, Search, Admin
- **Categories (`/api/categories`, public GET):** `GET /` (8 canonical trade categories + `General`, idempotently seeded by `DataSeeder`)
- **Quotations (`/api/quotations`):** `POST /`, `GET /job/{jobPostId}`, `GET /worker/{workerId}`, `GET /{id}/contact`, `PUT /{id}/accept`, `PUT /{id}/reject`
- **Chat (`/api/chat`):** `POST /send`, `POST /upload`, `GET /conversations`, `GET /conversation/{otherUserId}`
- **Notifications (`/api/notifications`):** `GET /user/{userId}`, `PUT /{id}/read`, `PUT /user/{userId}/read-all`, `DELETE /user/{userId}/clear-all`
- **Reviews (`/api/reviews`):** `POST /` (supports comma-separated `tags`), `POST /upload-photo`, `GET /worker/{workerId}`, `GET /check`
- **Search (`/api/search`):** `GET /`, `/category`, `/available`, `/nearby`, `/full`, `/suggestions`
- **Admin (`/api/admin`, `ROLE_ADMIN`):** `GET /dashboard`, `GET /complaints`, `PUT /complaints/{id}/status`
- **Users (`/api/users`, `ROLE_ADMIN` for management):** `GET /`, `GET /{id}`, `PUT /{id}`, `DELETE /{id}`

---
Related: [System Architecture](architecture.md) · [Testing & Local Setup](testing-and-deployment.md)
