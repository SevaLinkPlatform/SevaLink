# SevaLink System Architecture

## 1. High-Level Overview

SevaLink is a three-tier monorepo connecting Sri Lankan households (**Clients**) with NIC-verified local tradespeople (**Workers**), overseen by an operations **Admin** desk.

```mermaid
flowchart LR
    Client["Flutter App (Client Role)"] -->|HTTPS / REST + JWT| API["Spring Boot 3 API (:8080)"]
    Worker["Flutter App (Worker Role)"] -->|HTTPS / REST + JWT| API
    Admin["React Admin Panel (:5173)"] -->|HTTPS / REST + JWT| API
    API --> DB[("PostgreSQL 18")]
    API --> Uploads["Local File Storage (/api/public/uploads)"]
    API --> Mail["Gmail SMTP (Reset PIN & Admin Alerts)"]
    Client --> Maps["Google Maps + OSRM Route"]
    Worker --> Maps
```

> Note: Messaging and notifications use REST polling (`5s` chat, `8s` notifications) rather than WebSocket/STOMP.

## 2. Core Domain Model (ER Overview)

```mermaid
erDiagram
    USERS ||--o| WORKERS : "1:1 profile"
    CATEGORIES ||--o{ WORKERS : "trade"
    USERS ||--o{ JOB_POSTS : "client posts"
    CATEGORIES ||--o{ JOB_POSTS : "category"
    JOB_POSTS ||--o{ JOB_TIMELINE : "milestones"
    JOB_POSTS ||--o{ QUOTATIONS : "bids"
    WORKERS ||--o{ QUOTATIONS : "submits"
    JOB_POSTS ||--o{ REVIEWS : "rated"
    JOB_POSTS ||--o{ COMPLAINTS : "disputed"
    USERS ||--o{ CHAT_MESSAGES : "sends/receives"
    USERS ||--o{ NOTIFICATIONS : "receives"
```

| Entity | Table | Primary Responsibility |
|---|---|---|
| `User` | `users` | Account credentials, role (`CLIENT`, `WORKER`, `ADMIN`), contact info, active/blocked state, alert flags |
| `Worker` | `workers` | Trade category, hourly rate, experience, rating aggregate, GPS coordinates, KYC status (`PENDING`, `VERIFIED`, `REJECTED`), NIC & police report URLs |
| `Category` | `categories` | Service trade taxonomy (Electrician, Plumber, Carpenter, Cleaner, etc.) |
| `JobPost` | `job_posts` | Client service request, approximate/exact GPS coordinates, budget range, urgency, status (`OPEN`, `ASSIGNED`, `COMPLETED`, `CANCELLED`), dual payment confirmation flags |
| `JobTimeline` | `job_timeline` | Ordered milestone entries for a job |
| `Quotation` | `quotations` | Worker bid (`proposedPrice`, `eta`, `message`, `status`: `PENDING`, `ACCEPTED`, `REJECTED`) |
| `ChatMessage` | `chat_messages` | 1:1 text/image messages optionally linked to a `JobPost` |
| `Notification` | `notifications` | In-app alerts linked to a user and job |
| `Review` | `reviews` | 1–5 star rating, comment, and photo URLs; recalculates worker rating |
| `Complaint` | `complaints` | Dispute filed against a job; triaged and resolved by Admin |

## 3. Authentication & Role Flow

1. Client/Worker/Admin authenticates via `POST /api/auth/login` (email or phone + BCrypt password).
2. Backend issues an **HS512 JWT Access Token** (24h, contains `email` + `role`) and **Refresh Token** (7d).
3. Flutter stores tokens in `flutter_secure_storage` and attaches `Authorization: Bearer <token>` via `TokenInterceptor`.
4. Admin stores the session token in `localStorage` and attaches it via `authHeaders()` in `src/lib/api.js`.
5. Public registration (`POST /api/auth/register`) only permits `CLIENT` or `WORKER` roles; `ADMIN` accounts are provisioned via database seeders or existing admins.

## 4. Job Lifecycle & Privacy Model

1. **Post (`OPEN`):** Client creates a job with category, description, budget, and map pin. Exact address and coordinates are masked for browsing workers until a quote is accepted.
2. **Bid (`QUOTE_RECEIVED`):** Only `VERIFIED` workers can submit quotations (`PENDING`).
3. **Accept (`ASSIGNED`):** Client accepts one quote; competing quotes are automatically marked `REJECTED`, exact job coordinates unlock, and worker/client phone contact is revealed.
4. **Execute:** Worker progresses milestones (`WORKER_EN_ROUTE` -> `WORKER_ARRIVED` -> `JOB_STARTED` -> `JOB_DONE`), with live GPS tracking and OSRM route preview.
5. **Settle (`COMPLETED`):** Both client and worker confirm payment (`clientPaymentConfirmed` + `workerPaymentConfirmed`). Worker `totalJobs` increments once upon completion.
6. **Review / Dispute:** Client submits a star rating & review; either party can file a complaint handled in the Admin Disputes console.

---
Related: [Backend API Reference](backend-api.md) · [Flutter Mobile App](flutter-app.md) · [Admin Panel](admin-panel.md)
