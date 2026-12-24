<div align="center">
  <img src="assets/images/restaurant-mark.png" width="108" alt="Smart Restaurant logo" />

  <h1>Smart Restaurant</h1>
  <p><strong>QR-based dine-in ordering and restaurant management</strong></p>
  <p>Scan a table. Explore the menu. Order food. Follow every step of service.</p>

  <a href="https://smart-restaurant-cfc8a.web.app">Live web app</a> ·
  <a href="https://github.com/atiqurrehman112/smart_restaurant/releases">Android releases</a> ·
  <a href="docs/DEMO_GUIDE.md">Local demo</a> ·
  <a href="docs/USER_GUIDE.md">User guide</a>
</div>

---

## Overview

Smart Restaurant is a cross-platform university project that connects customers, waiters, kitchen staff and administrators in a single restaurant workflow. Customers scan a table QR code, browse the live menu, customize orders, request table services and track their orders. Restaurant staff manage the same workflow through role-specific dashboards.

The project uses Flutter for Android and responsive Web, Firebase for authentication and live data, an Express API for trusted operations, and Groq for optional conversational menu discovery.

| Platform | Status |
| --- | --- |
| Web | [Open live demonstration](https://smart-restaurant-cfc8a.web.app) |
| Android | Version **1.1.1 (build 12)**, ARM64; signed APK publication pending |
| Source | Flutter and Node.js; local emulator setup included |
| Currency | PKR |
| AI languages | English, Urdu, Roman Urdu |

## Interface preview

### Customer Android app

<table>
  <tr>
    <th>Home &amp; table services</th>
    <th>Digital menu</th>
    <th>Table connection</th>
  </tr>
  <tr>
    <td valign="top"><img src="docs/screenshots/customer-home.webp" width="240" alt="Customer home with featured food and four table service shortcuts" /></td>
    <td valign="top"><img src="docs/screenshots/customer-menu.webp" width="240" alt="Menu categories, prices and add-to-cart controls" /></td>
    <td valign="top"><img src="docs/screenshots/customer-table-session.webp" width="240" alt="QR table connection showing an expired session and reconnection controls" /></td>
  </tr>
</table>

### Smart AI Waiter

<table>
  <tr>
    <th>Conversational launcher</th>
    <th>Budget recommendation</th>
    <th>Meal combination</th>
  </tr>
  <tr>
    <td valign="top"><img src="docs/screenshots/ai-waiter-welcome.webp" width="240" alt="AI waiter introduction with English, Urdu and Roman Urdu choices" /></td>
    <td valign="top"><img src="docs/screenshots/ai-waiter-budget.webp" width="240" alt="Chicken dish recommendation within PKR 900" /></td>
    <td valign="top"><img src="docs/screenshots/ai-waiter-meal.webp" width="240" alt="AI meal recommendation with two items, combined price and add entire meal control" /></td>
  </tr>
</table>

[View contextual conversation](docs/screenshots/ai-waiter-conversation.webp) · [View local fallback example](docs/screenshots/ai-waiter-fallback.webp)

### Restaurant operations (Web)

<table>
  <tr>
    <th>Admin restaurant overview</th>
    <th>Menu management</th>
  </tr>
  <tr>
    <td valign="top"><img src="docs/screenshots/admin-overview.webp" width="470" alt="Administrator dashboard with orders, sales, payments and table occupancy summary" /></td>
    <td valign="top"><img src="docs/screenshots/admin-menu-management.webp" width="470" alt="Administrator menu editor with categories, search and availability filters" /></td>
  </tr>
  <tr>
    <th>Table management</th>
    <th>Kitchen dashboard</th>
  </tr>
  <tr>
    <td valign="top"><img src="docs/screenshots/admin-table-management.webp" width="470" alt="Table management showing seating capacity and availability" /></td>
    <td valign="top"><img src="docs/screenshots/kitchen-dashboard.webp" width="470" alt="Kitchen staff dashboard with accepted, preparing and ready columns" /></td>
  </tr>
</table>

### Waiter dashboard

<table>
  <tr><th>Incoming orders</th><th>Assistance requests</th><th>Complimentary reward fulfilment</th></tr>
  <tr>
    <td valign="top"><img src="docs/screenshots/waiter-orders.webp" width="310" alt="Waiter order queue with status and table filters"/></td>
    <td valign="top"><img src="docs/screenshots/waiter-assistance.webp" width="310" alt="Waiter assistance request queue with acknowledge action"/></td>
    <td valign="top"><img src="docs/screenshots/waiter-rewards.webp" width="310" alt="Waiter complimentary reward fulfilment queue"/></td>
  </tr>
</table>

[**Browse all 22 screenshots**](docs/screenshots/README.md), including cart, analytics, assistance, reviews, loyalty, and restaurant settings. These are actual owner-provided captures, not generated mockups. The states, counts, and prices reflect the time of capture; menu and operational data can change. The waiter dashboard includes incoming orders, assistance requests, and reward fulfilment.

## Features

| Customer experience | Restaurant operations |
| --- | --- |
| QR table connection and verified dining sessions | Administrator, waiter and kitchen dashboards |
| Live menu, categories, search and dish customization | Menu, table and staff management |
| Cart, server-validated checkout and order history | Order acceptance, preparation and serving |
| Order tracking and in-app notifications | Manual payment confirmation and order completion |
| Call waiter, water, bill and other assistance | Assistance queue, reviews and operational analytics |
| Private reviews and loyalty rewards | Reward policy and fulfilment management |
| Floating conversational AI Waiter | Verified per-serving nutrition and allergen editing |

### Smart AI Waiter

- Understands common requests in English, Urdu and Roman Urdu.
- Maintains conversation context for comparisons, previous suggestions and meal substitutions.
- Matches the live menu by budget, food preferences, calories, protein and serving weight.
- Recommends main dishes with drinks and sides under one budget.
- Offers individual Add to Cart and Add Entire Meal controls.
- Uses a local fallback for common requests and provider limitations.

Only published nutrition and current menu data are used. Missing nutrition remains unknown. The AI never creates prices, places orders or guarantees allergy safety. See [AI behavior and privacy](docs/PHASE_13.md).

## How it works

```mermaid
flowchart LR
    A["Scan table QR"] --> B["Verify dining session"]
    B --> C["Browse menu or chat with AI"]
    C --> D["Customize and add to cart"]
    D --> E["Server-priced checkout"]
    E --> F["Waiter accepts"]
    F --> G["Kitchen prepares"]
    G --> H["Waiter serves"]
    H --> I["Admin records payment"]
    I --> J["Complete order"]
    J --> K["Eligible loyalty reward / private review"]
```

Unused table sessions expire after 10 minutes of inactivity, or 15 minutes with an unsubmitted cart. An absolute two-hour security deadline remains in place. Active orders, unpaid bills and other valid diners can keep a table occupied even when one customer session expires.

## System architecture

```mermaid
flowchart TD
    subgraph CLIENT["Flutter client"]
      A["Android app"]
      B["Responsive web"]
      C["Customer / staff interfaces"]
      A --- C
      B --- C
    end
    C -->|"Authentication"| D["Firebase Authentication"]
    C -->|"Scoped live reads"| E["Cloud Firestore"]
    C -->|"Authenticated operations"| F["Node.js 22 / Express API"]
    F -->|"Trusted reads and transactions"| E
    F -->|"Optional intent interpretation"| G["Groq API"]
    F -->|"Verify identity and staff claims"| D
    H["Firebase Hosting"] -. "Serves web application" .-> B
```

The backend is shared between the Express API and local Firebase callable functions. Privileged operations are authorized on the server; direct client writes to order, payment and operational records are denied. See [system architecture](docs/SYSTEM_ARCHITECTURE.md), [database schema](docs/DATABASE_SCHEMA.md) and [security](docs/SECURITY.md).

## Technology stack

| Layer | Technology |
| --- | --- |
| Frontend | Flutter 3.50, Dart 3.14, Material 3 |
| Authentication | Firebase Authentication |
| Database | Cloud Firestore |
| Backend | Node.js 22, Express and shared Firebase callable services |
| AI | Groq, server-side integration with local fallback |
| Hosting | Firebase Hosting; Vercel API |
| Android | ARM64 release APK, local owner-controlled signing |
| Testing | Flutter, Chrome, Firebase Emulator Suite, Node.js |
| CI | Restricted GitHub Actions unsigned Android release build |

## Project structure

```text
smart_restaurant/
├── android/                 Android configuration
├── assets/                  Brand, fonts and food photography
├── docs/                    Architecture, guides, tests and screenshots
├── functions/               Express API and shared backend services
├── lib/
│   ├── core/                Configuration and shared services
│   └── features/
│       ├── auth/            Authentication and role gates
│       ├── catalog/         Menu models and screens
│       ├── customer/        Customer navigation
│       ├── cart/            Cart management
│       ├── tables/          QR and dining sessions
│       ├── orders/          Checkout and tracking
│       ├── management/      Staff operations
│       ├── hospitality/     Assistance, reviews and loyalty
│       ├── notifications/   In-app alerts
│       └── smart_waiter/    Conversational recommendations
├── test/                    Automated regression tests
├── integration_test/        Device integration tests
├── tools/                   Local setup and verification helpers
├── firebase.json            Firebase configuration
└── firestore.rules          Database authorization rules
```

## Run locally

The recommended demonstration environment uses **local Firebase emulators**. It does not require production credentials or a Groq API key.

### Prerequisites

- Flutter 3.50 and Dart 3.14
- Node.js (backend target 22) and npm
- Firebase CLI and a compatible Java installation
- Chrome for Web, or Android Studio with an emulator for Android

### 1. Clone and install

```powershell
git clone https://github.com/atiqurrehman112/smart_restaurant.git
cd smart_restaurant
flutter doctor -v
flutter pub get
npm ci
npm --prefix functions ci
if (!(Test-Path functions/.env.local)) {
  Copy-Item functions/.env.example functions/.env.local
}
```

### 2. Start Firebase emulators

In a separate terminal:

```powershell
npm run emulators
```

Generate the disposable local demonstration tables, menu and hospitality policy in another terminal:

```powershell
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8085'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
npm run seed:tables
npm run seed:menu
npm run seed:hospitality
```

See the [demo guide](docs/DEMO_GUIDE.md) for Java setup and emulator-only staff provisioning. Never seed production.

### 3. Run the client

Web:

```powershell
flutter run -d chrome --web-port=5001 --no-web-resources-cdn --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

Android emulator (replace the device ID with one returned by `flutter devices`):

```powershell
flutter devices
flutter run -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

To exercise the local Express API rather than callable functions, follow [the free-cloud setup guide](docs/FREE_CLOUD_DEPLOYMENT.md).

## Android installation

The [Releases page](https://github.com/atiqurrehman112/smart_restaurant/releases) is the intended distribution location for the owner-signed APK. A verified unsigned ARM64 build was produced by [GitHub Actions](https://github.com/atiqurrehman112/smart_restaurant/actions/runs/50541595283), and the owner reports verifying the signed APK. The signed file has not been uploaded to GitHub yet.

Release details, signing requirements and verification are documented in [version 1.1.1 release notes](docs/RELEASE_1.1.1.md).

## Validation

The final conversational application source reported the following local checks in the [testing report](docs/TESTING_REPORT.md).

| Test suite | Passed |
| --- | ---: |
| Full Flutter Chrome WebAssembly suite | 247 |
| Focused Chrome JavaScript regressions | 82 |
| Node regression tests | 37 |
| Firebase security and callable emulators | 101 |
| Express API integration | 105 |
| Vercel-compatible integration | 105 |
| Total test executions (overlapping coverage) | **677** |

Flutter analysis and formatting passed for the reported build. Groq provider responses in these automated tests were simulated; production behavior and device testing are separate. The documented results are not a fresh test run of this README update.

Test commands (run backend suites separately):

```powershell
flutter analyze
flutter test
node --test test/*.test.mjs
npm run test:security
npm run test:http
npm run test:vercel
```

## Documentation

- [Local demo and viva walkthrough](docs/DEMO_GUIDE.md)
- [User guide](docs/USER_GUIDE.md)
- [System architecture](docs/SYSTEM_ARCHITECTURE.md)
- [Database schema](docs/DATABASE_SCHEMA.md)
- [API reference](docs/API_REFERENCE.md)
- [Security model](docs/SECURITY.md)
- [Testing report](docs/TESTING_REPORT.md)
- [Phase 13 implementation](docs/PHASE_13.md)
- [Android signing and build guide](docs/ANDROID_UNSIGNED_CI.md)
- [Deployment runbook](docs/DEPLOYMENT_GUIDE.md)
- [Development history](DEVELOPMENT_HISTORY.md)

## Project team

Atiq ur Rehman · Ayesha · Khalid · Ahmed

Individual contributions are to be confirmed by the team. The repository's commit history records code changes.

## Security and acknowledgements

Do not commit passwords, service-account keys, Groq secrets, signing keystores, live QR invitation references, or private customer data. Firebase client configuration is distinct from server credentials. Production deployments, signing, and live data changes require separate owner approval.

Food photography credits: [image sources and licenses](assets/images/food/SOURCES.md). Bundled heading font license: [OFL](assets/fonts/OFL.txt).

---

Developed as a university software project for a QR-enabled restaurant experience.
