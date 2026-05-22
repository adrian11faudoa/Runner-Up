# FitFlow — Professional Fitness Tracking Platform

> A production-ready, cross-platform fitness tracking app combining the best of Strava, Nike Run Club, and RunnerUp — with integrated monetization, AI coaching, and scalable cloud infrastructure.

![FitFlow Banner](docs/banner.png)

---

## 📋 Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Tech Stack](#tech-stack)
- [Architecture](#architecture)
- [Getting Started](#getting-started)
- [Backend Setup](#backend-setup)
- [Flutter Setup](#flutter-setup)
- [Docker Deployment](#docker-deployment)
- [Monetization](#monetization)
- [API Documentation](#api-documentation)
- [Testing](#testing)
- [CI/CD](#cicd)
- [Security & GDPR](#security--gdpr)
- [Contributing](#contributing)

---

## Overview

FitFlow is a full-stack, offline-first fitness tracking platform supporting:

- 🏃 Running, Walking, Hiking, Cycling
- 🏋️ Gym Cardio, HIIT, Martial Arts, Aerobics
- 📍 Real-time GPS tracking with OpenStreetMap
- 🤖 AI-powered workout recommendations
- 💰 Google AdMob + Stripe subscription monetization
- ☁️ Multi-device cloud sync with offline-first logic

---

## Features

### Activity Tracking
- Start / Pause / Resume / Stop workouts
- Real-time GPS with background tracking
- Distance, pace, calories, elevation, heart rate, steps, speed
- Voice coaching, auto-pause, lap/split tracking
- Lock-screen workout controls

### Workout History
- Calendar view, timeline, detailed stats
- Interactive maps, route replay
- GPX/CSV export, personal records
- Weekly/monthly trends

### Cloud Sync
- Multi-device sync, offline-first queue
- Encrypted backup and restore

### Social
- Follow users, like/comment workouts
- Share routes, public/private profiles
- Challenges, leaderboards, achievement badges

### AI Features
- AI workout recommendations
- Smart pacing, fatigue estimation
- VO2 max prediction, adaptive training plans

### Monetization
- Google AdMob (banner, native, rewarded, interstitial)
- Stripe subscriptions (Free / Pro Monthly / Pro Yearly)
- Ad-free for premium users, full analytics

---

## Tech Stack

| Layer | Technology |
|-------|-----------|
| Frontend | Flutter 3.x (Dart) |
| Backend | FastAPI (Python 3.11) |
| Local DB | SQLite (Drift ORM) |
| Cloud DB | PostgreSQL 15 |
| Cache | Redis 7 |
| Maps | OpenStreetMap (flutter_map) |
| Auth | JWT + Google/Apple OAuth2 |
| Storage | AWS S3 / MinIO |
| Payments | Stripe |
| Ads | Google AdMob |
| Container | Docker + Docker Compose |
| CI/CD | GitHub Actions |

---

## Architecture

```
fitflow/
├── flutter_app/                  # Flutter frontend
│   ├── lib/
│   │   ├── core/                 # Core utilities, constants, DI
│   │   │   ├── di/               # Dependency injection (GetIt)
│   │   │   ├── network/          # HTTP client, interceptors
│   │   │   ├── storage/          # Local storage (Hive/Drift)
│   │   │   ├── theme/            # Material Design 3 theme
│   │   │   └── utils/            # Helpers, extensions
│   │   ├── features/             # Feature modules
│   │   │   ├── auth/             # Authentication
│   │   │   ├── dashboard/        # Home dashboard
│   │   │   ├── tracking/         # Live workout tracking
│   │   │   ├── history/          # Workout history
│   │   │   ├── analytics/        # Stats & charts
│   │   │   ├── social/           # Social features
│   │   │   ├── challenges/       # Challenges & badges
│   │   │   ├── ai_coaching/      # AI recommendations
│   │   │   ├── subscription/     # Premium & payments
│   │   │   ├── settings/         # App settings
│   │   │   └── ads/              # AdMob integration
│   │   └── shared/               # Shared widgets, models
│   ├── test/                     # Unit & integration tests
│   └── pubspec.yaml
├── backend/                      # FastAPI backend
│   ├── app/
│   │   ├── api/                  # Route handlers
│   │   ├── models/               # SQLAlchemy models
│   │   ├── schemas/              # Pydantic schemas
│   │   ├── services/             # Business logic
│   │   ├── middleware/           # Auth, logging, CORS
│   │   └── core/                 # Config, security
│   ├── migrations/               # Alembic migrations
│   ├── tests/                    # Pytest tests
│   └── requirements.txt
├── docker/                       # Docker configurations
│   ├── docker-compose.yml
│   ├── docker-compose.prod.yml
│   └── nginx/
├── docs/                         # Documentation
└── scripts/                      # Setup & deployment scripts
```

---

## Getting Started

### Prerequisites

```bash
# Required
- Flutter SDK 3.16+
- Python 3.11+
- Docker & Docker Compose
- PostgreSQL 15 (or use Docker)
- Redis 7 (or use Docker)
```

### Quick Start (Docker)

```bash
git clone https://github.com/yourorg/fitflow.git
cd fitflow

# Copy environment files
cp backend/.env.example backend/.env
cp flutter_app/.env.example flutter_app/.env

# Edit your environment variables
nano backend/.env

# Start all services
docker-compose -f docker/docker-compose.yml up -d

# Run migrations
docker-compose exec api alembic upgrade head

# Seed test data
docker-compose exec api python scripts/seed_data.py
```

---

## Backend Setup

### Local Development

```bash
cd backend

# Create virtual environment
python -m venv venv
source venv/bin/activate  # Windows: venv\Scripts\activate

# Install dependencies
pip install -r requirements.txt

# Set up environment
cp .env.example .env
# Edit .env with your credentials

# Run migrations
alembic upgrade head

# Start server
uvicorn app.main:app --reload --port 8000
```

### Environment Variables

```env
# Database
DATABASE_URL=postgresql://fitflow:password@localhost:5432/fitflow
REDIS_URL=redis://localhost:6379

# Auth
SECRET_KEY=your-secret-key-min-32-chars
ALGORITHM=HS256
ACCESS_TOKEN_EXPIRE_MINUTES=30
REFRESH_TOKEN_EXPIRE_DAYS=30

# Google OAuth
GOOGLE_CLIENT_ID=your-google-client-id
GOOGLE_CLIENT_SECRET=your-google-client-secret

# Apple OAuth
APPLE_CLIENT_ID=com.yourapp.fitflow
APPLE_TEAM_ID=your-team-id
APPLE_KEY_ID=your-key-id
APPLE_PRIVATE_KEY=your-private-key

# Stripe
STRIPE_SECRET_KEY=sk_live_...
STRIPE_WEBHOOK_SECRET=whsec_...
STRIPE_PRO_MONTHLY_PRICE_ID=price_...
STRIPE_PRO_YEARLY_PRICE_ID=price_...

# AWS S3
AWS_ACCESS_KEY_ID=your-access-key
AWS_SECRET_ACCESS_KEY=your-secret-key
AWS_S3_BUCKET=fitflow-media
AWS_REGION=us-east-1

# AI (OpenAI for coaching)
OPENAI_API_KEY=sk-...

# App
ENVIRONMENT=development
DEBUG=true
ALLOWED_ORIGINS=http://localhost:3000,https://fitflow.app
```

---

## Flutter Setup

```bash
cd flutter_app

# Install dependencies
flutter pub get

# Generate code (models, routes, DI)
flutter pub run build_runner build --delete-conflicting-outputs

# Run on device/emulator
flutter run

# Build release APK
flutter build apk --release

# Build iOS
flutter build ios --release
```

### Flutter Environment

```dart
// flutter_app/lib/core/config/app_config.dart
class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.fitflow.app/v1',
  );
  static const String admobBannerAdUnitId = String.fromEnvironment(
    'ADMOB_BANNER_ID',
    defaultValue: 'ca-app-pub-3940256099942544/6300978111', // Test ID
  );
  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_KEY',
    defaultValue: '',
  );
}
```

---

## Docker Deployment

```bash
# Development
docker-compose -f docker/docker-compose.yml up -d

# Production
docker-compose -f docker/docker-compose.prod.yml up -d

# Scale API workers
docker-compose -f docker/docker-compose.prod.yml up -d --scale api=4

# View logs
docker-compose logs -f api

# Run migrations
docker-compose exec api alembic upgrade head
```

---

## Monetization

### Google AdMob Integration

1. **Create AdMob Account**: [admob.google.com](https://admob.google.com)
2. **Register your app** and get App IDs
3. **Create ad units**:
   - Banner: Dashboard, History, Stats screens
   - Interstitial: Workout completion
   - Rewarded: Premium insights
   - Native: Social feed
4. **Update** `flutter_app/lib/features/ads/ad_config.dart` with your real ad unit IDs
5. **Initialize** AdMob in `main.dart`

Ad Placement Rules (NEVER violate):
- ❌ Never during active workouts
- ✅ Dashboard (banner only)
- ✅ History page (banner + native)
- ✅ Stats page (banner)
- ✅ Workout completion (interstitial, max 1/session)
- ✅ Premium insights gate (rewarded)

### Stripe Subscriptions

1. **Create Stripe account**: [stripe.com](https://stripe.com)
2. **Create Products & Prices** in Stripe dashboard:
   - Pro Monthly: $9.99/month
   - Pro Yearly: $79.99/year (33% savings)
3. **Set webhook** endpoint: `https://api.fitflow.app/v1/payments/webhook`
4. **Configure** events: `customer.subscription.*`, `invoice.*`
5. **Update** price IDs in `.env`

### Revenue Analytics

Access revenue dashboard at: `https://api.fitflow.app/admin/analytics`

Tracks:
- Daily/monthly ad revenue (AdMob data)
- Subscription MRR, churn rate, LTV
- Conversion funnel (free → trial → paid)
- ARPU, DAU, MAU

---

## API Documentation

Interactive docs available at:
- Swagger UI: `http://localhost:8000/docs`
- ReDoc: `http://localhost:8000/redoc`
- OpenAPI JSON: `http://localhost:8000/openapi.json`

### Key Endpoints

```
POST   /v1/auth/register
POST   /v1/auth/login
POST   /v1/auth/google
POST   /v1/auth/apple
POST   /v1/auth/refresh

GET    /v1/workouts
POST   /v1/workouts
GET    /v1/workouts/{id}
PUT    /v1/workouts/{id}
DELETE /v1/workouts/{id}
GET    /v1/workouts/{id}/export/gpx
GET    /v1/workouts/{id}/export/csv

GET    /v1/users/me
PUT    /v1/users/me
GET    /v1/users/{id}/profile
POST   /v1/users/{id}/follow

GET    /v1/analytics/summary
GET    /v1/analytics/trends
GET    /v1/analytics/vo2max
GET    /v1/analytics/training-load

GET    /v1/challenges
POST   /v1/challenges/{id}/join
GET    /v1/challenges/{id}/leaderboard

POST   /v1/ai/recommendations
POST   /v1/ai/training-plan
GET    /v1/ai/pacing-advice

POST   /v1/payments/subscribe
POST   /v1/payments/cancel
POST   /v1/payments/webhook
GET    /v1/payments/status

POST   /v1/sync/push
GET    /v1/sync/pull
GET    /v1/sync/status
```

---

## Testing

```bash
# Backend tests
cd backend
pytest tests/ -v --cov=app --cov-report=html

# Flutter unit tests
cd flutter_app
flutter test

# Flutter integration tests
flutter test integration_test/

# Load testing (k6)
k6 run scripts/load_test.js
```

Test coverage targets:
- Backend: >85% coverage
- Flutter: >70% coverage
- Integration: All critical user flows

---

## CI/CD

GitHub Actions workflows in `.github/workflows/`:

- `test.yml` — Run all tests on PR
- `build.yml` — Build Flutter APK/IPA on merge
- `deploy-api.yml` — Deploy backend to production
- `deploy-app.yml` — Submit to stores (Fastlane)

---

## Security & GDPR

### Data Privacy
- All personal data encrypted at rest (AES-256)
- GPS data processed on-device, synced with consent
- GDPR consent flow on first launch
- Data export: `GET /v1/users/me/export`
- Data deletion: `DELETE /v1/users/me`

### GDPR Compliance
- Cookie consent management (OneTrust integration)
- Ad consent via Google UMP SDK
- Right to erasure implemented
- Data portability (JSON/GPX export)
- Privacy policy: `/privacy`
- Terms of service: `/terms`

### Security
- JWT with refresh token rotation
- HTTPS enforced everywhere
- Rate limiting: 100 req/min (public), 1000 req/min (authenticated)
- SQL injection prevention (SQLAlchemy ORM)
- XSS prevention, CORS properly configured
- Secrets in environment variables only

---

## License

MIT License — see [LICENSE](LICENSE)

---

## Support

- 📧 support@fitflow.app
- 📖 Docs: [docs.fitflow.app](https://docs.fitflow.app)
- 🐛 Issues: [GitHub Issues](https://github.com/yourorg/fitflow/issues)
