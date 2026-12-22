# SevaLink Admin Panel (`sevalink-admin`)

Operations web dashboard built with **React 19**, **Vite 8**, **Tailwind CSS v4**, **Recharts 3**, and **Lucide React**.

## 1. Modular Structure

```text
sevalink-admin/src/
├── main.jsx                  # Entry point (wraps App with ToastProvider)
├── index.css                 # Tailwind v4 @theme design tokens & motion utilities
├── api.js                    # Backward-compatible re-export of src/lib/api.js
├── lib/
│   └── api.js                # REST client (Bearer token, 401 handling, all admin endpoints)
├── components/
│   ├── BrandMark.jsx         # Flat SevaLink terracotta handshake mark + wordmark
│   ├── Sidebar.jsx           # Fixed warm-dark (#121214) navigation with Lucide icons
│   ├── StatCard.jsx          # Tabular KPI card (label, figure, quiet meta)
│   ├── StatusBadge.jsx       # Semantic status pills (Verified, Pending, Rejected, etc.)
│   ├── Modal.jsx             # Unified accessible dialog with smooth scale/fade entrance
│   ├── ToggleSwitch.jsx      # Hoisted controlled toggle switch
│   └── ToastProvider.jsx     # Non-blocking toast stack replacing window.alert()
├── pages/
│   ├── DashboardPage.jsx     # Platform overview KPIs and quick operational summary
│   ├── WorkersPage.jsx       # Worker roster, filters, NIC + police report KYC modals
│   ├── UsersPage.jsx         # Client/worker accounts, edit role/profile, block/unblock
│   ├── JobsPage.jsx          # Job moderation, status filters, edit & delete modals
│   ├── AnalyticsPage.jsx     # Live computed Recharts charts (single accent), top workers, recent activity
│   ├── DisputesPage.jsx      # Complaint queue, details viewer, resolve/suspend workflow
│   └── SettingsPage.jsx      # Admin profile, password update, notification & platform toggles
├── Login.jsx                 # Split editorial login + PIN password reset flow
└── App.jsx                   # Authenticated shell orchestrating shared data loaders & active page
```

## 2. Configuration

Set `VITE_API_BASE` in `.env` (defaults to `http://localhost:8080`).

## 3. Commands

```bash
cd sevalink-admin
npm install
npm run dev       # Local dev server (http://localhost:5173)
npm run lint      # ESLint check (0 warnings/errors target)
npm run build     # Production Vite build
```

---
Related: [Unified Design System](design-system.md) · [Backend API Reference](backend-api.md)
