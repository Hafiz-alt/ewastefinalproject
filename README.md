# ♻️ ExoWaste – Smart E-Waste Management Platform

> A full-stack web application for responsible e-waste disposal, built with Vite, Tailwind CSS, and Supabase.

🌐 [Hosted demo](https://exowaste.vercel.app/) · Undergraduate project, 2025

The free-tier Supabase project can pause when inactive. If the hosted demo shows a sleeping database, consult the source code or run a separate local/test environment.

---

## 🚀 Problem

Improper disposal of electronic waste leads to:

* Environmental pollution
* Loss of recyclable materials
* Lack of awareness about nearby collection centers

ExoWaste provides a digital solution to connect users with proper e-waste disposal systems.

---

## ✨ Features

### 👤 User Side

* 🔐 Authentication (Supabase Auth)
* 📍 Locate nearby e-waste collection centers
* ♻️ Submit e-waste pickup requests
* 🧾 Track request status
* 📊 Dashboard with activity history

### 🛠 Admin Side

* 📦 Manage e-waste requests
* 👥 View registered users
* 🏢 Add / manage collection centers
* 📈 Monitor platform activity

---

## 🧠 Tech Stack

### Frontend

* ⚡ Vite
* 🎨 Tailwind CSS
* ⚛️ React
* 🧭 React Router

### Backend (BaaS)

* 🟢 Supabase

  * Authentication
  * PostgreSQL Database
  * Row Level Security
  * Storage

### Deployment

* ▲ Vercel

---

## 🏗️ Architecture

Client (React + Vite)
⬇
Supabase (Auth + Database + Storage)

No traditional backend server — fully serverless.

---

## 🔒 Environment Variables

Create an untracked `.env.local` file for a separate development Supabase project. Use only its public anonymous/publishable key, never the service-role key:

```env
VITE_SUPABASE_URL=your_project_url
VITE_SUPABASE_ANON_KEY=your_anon_key
```

---

## 🖥️ Local Setup

```bash
git clone https://github.com/Hafiz-alt/ewastefinalproject.git
cd ewastefinalproject
npm ci
npm run dev
```

---

## 🧪 Reproduce the build

Node 24 and npm 11 were used for the December 31, 2026 local production-build check.

```bash
npm ci
npm run build
npm run preview
```

For a credential-free local browser smoke test, install Python Playwright and build with a dummy endpoint, then run the supplied script. It intercepts the database health read with an empty test response and blocks all non-local requests.

```bash
python -m pip install playwright
python -m playwright install chromium
VITE_SUPABASE_URL=http://127.0.0.1:59999 VITE_SUPABASE_ANON_KEY=local-demo-non-secret npm run build
python scripts/smoke_web.py
```

For PowerShell, set the two variables with `$env:VITE_SUPABASE_URL = 'http://127.0.0.1:59999'` and `$env:VITE_SUPABASE_ANON_KEY = 'local-demo-non-secret'` before running `npm run build`.

A successful build does not confirm authentication or database access. For functional testing, configure a separate Supabase project and review/apply the SQL in `supabase/migrations/` in order. Verify role permissions before entering any actual data.

### Manual smoke checklist

- Open the landing page and navigate to Sign in and Register.
- In a test-only database, register a test account, sign in/out and confirm ordinary users cannot access administrative data.
- Create a synthetic pickup request, verify it appears in the user's history, and confirm status changes through an authorized test admin.
- Verify the application handles an unavailable test backend by showing the sleeping database screen.
- Do not use real user records or production credentials for portfolio screenshots.

The production build and browser smoke check (landing → login screen with email/password fields; no form submission) succeeded locally. Authenticated flows, database policy behavior and live pickup processing have not been reverified.

## 📸 Demo evidence

Screenshots from the actual locally built React app with an intercepted empty database health response (not a production account). No user data are shown.

| Landing screen | Login screen |
|---|---|
| ![ExoWaste landing page](./docs/screenshots/landing.png) | ![ExoWaste sign-in page](./docs/screenshots/login.png) |

The landing page uses hard-coded illustrative impact figures, fictional user scenarios (not actual customer testimonials), and example partner categories. These are not adoption metrics or confirmed partnerships. For screenshots of authenticated dashboards, use a separate test database populated only with synthetic records.

---

## 📌 Key Learning Outcomes

* Full-stack development using Supabase (no custom backend)
* Secure authentication & database design
* Production deployment on Vercel
* Environment variable management
* Role-based dashboard design and database access policies (review in a separate test database)

---

## 🗺️ Future Enhancements

* 📱 Mobile responsive optimization
* 🔔 Email notifications for pickup status
* 🧠 AI-based e-waste category detection
* 📊 Advanced analytics dashboard

---

## 👨‍💻 Author

**Hafiz**
MCA Student | Full Stack Developer

📧 [hafizmdph88172@gmail.com](mailto:hafizmdph88172@gmail.com)
💼 GitHub: https://github.com/Hafiz-alt

---

## ⭐ Show Your Support

If you like this project, give it a ⭐ on GitHub!
