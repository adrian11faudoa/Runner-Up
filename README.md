# Runner Up — Professional Fitness Tracking Platform

> Cross-platform fitness app combining Strava + Nike Run Club features — with AI coaching, AdMob monetization, Stripe subscriptions, and full AWS infrastructure.

---

## Tech Stack

| Layer | Technology |
|---|---|
| Mobile | Flutter 3.x (Dart) |
| Backend | FastAPI (Python 3.11) |
| Database | PostgreSQL 15 (Aurora Serverless v2) |
| Cache | Redis 7 (ElastiCache) |
| Maps | OpenStreetMap (flutter_map) |
| Auth | JWT + Google / Apple OAuth2 |
| Storage | AWS S3 + CloudFront CDN |
| Payments | Stripe (subscriptions + 7-day trial) |
| Ads | Google AdMob (banner, interstitial, rewarded, native) |
| AI | OpenAI GPT-4o-mini (coaching, summaries, training plans) |
| Container | Docker + ECS Fargate |
| CI/CD | GitHub Actions → ECR → ECS |
| IaC | Terraform (VPC, ECS, RDS, Redis, ALB, CloudFront) |

---

## Project Structure

```
runnerup/
├── backend/              FastAPI API (auth, workouts, analytics, AI, payments, sync)
├── flutter_app/          Flutter mobile app (iOS + Android)
├── aws/
│   ├── terraform/        Infrastructure as Code (9 modules)
│   └── task-definitions/ ECS task JSONs (api, worker, scheduler)
├── docker/               Local dev compose + nginx + postgres
├── scripts/              bootstrap, deploy, migrate, seed
└── docs/                 API reference, AdMob guide, AWS deployment
```

---

## Quick Start — Local Dev

```bash
# 1. Clone & configure
cp backend/.env.example backend/.env

# 2. Start services (PostgreSQL + Redis + MinIO)
docker compose -f docker/docker-compose.yml up -d

# 3. Run migrations & seed
docker compose exec api alembic upgrade head
docker compose exec api python scripts/seed_data.py

# 4. API docs
open http://localhost:8000/docs

# 5. Flutter
cd flutter_app && flutter pub get && flutter run
```

---

## Demo Credentials

| User | Email | Password | Tier |
|---|---|---|---|
| Alex Rivera | demo@runnerup.app | demo123456 | Free |
| Kim Lee | pro@runnerup.app | pro123456 | Pro Yearly |

---

## AWS Deployment — TL;DR

```bash
# 1. Bootstrap (run once)
./scripts/bootstrap-aws.sh

# 2. Fill secrets in AWS Secrets Manager
# 3. Configure terraform.tfvars
# 4. Apply infrastructure (~15 min)
cd aws/terraform/environments/prod && terraform init && terraform apply

# 5. Build & push Docker image
# 6. Run migrations: ./scripts/run-migrations.sh
# 7. Push to main → GitHub Actions auto-deploys
```

Monthly cost: ~$125–200/mo (2 Fargate tasks, Aurora Serverless, ElastiCache, ALB)

See **[docs/AWS_DEPLOYMENT.md](docs/AWS_DEPLOYMENT.md)** for full guide.

---

## Monetization

### Ads (Free tier — AdMob)
- Banner (Dashboard, History, Stats), Interstitial (workout completion, 5-min cooldown), Rewarded (premium insights), Native (social feed, 1 per 5 items)
- **Never during active workouts** (enforced in `AdManager._isWorkoutActive`)
- See **[docs/ADMOB_INTEGRATION.md](docs/ADMOB_INTEGRATION.md)**

### Subscriptions (Stripe)
| Plan | Price | Trial |
|---|---|---|
| Free | $0 | — |
| Pro Monthly | $9.99/mo | 7 days |
| Pro Yearly | $79.99/yr | 7 days |

Pro: ad-free, AI coaching, advanced analytics, heatmaps, unlimited backup

---

## API Reference

See **[docs/API.md](docs/API.md)**. Key endpoints:

```
POST /v1/auth/register          POST /v1/auth/google
POST /v1/auth/login             GET  /v1/workouts
POST /v1/workouts               GET  /v1/analytics/summary
GET  /v1/analytics/vo2max       POST /v1/ai/recommendations
POST /v1/payments/subscribe     POST /v1/sync/push
GET  /v1/sync/pull              GET  /v1/challenges
```

---

## Features

- **Activity Tracking** — Running, walking, cycling, hiking, HIIT, gym cardio, martial arts, aerobics
- **GPS Tracking** — OpenStreetMap, route polyline, elevation, auto-pause, lap splits, voice coaching
- **Offline First** — All data saved locally, synced to cloud when online (conflict resolution: server wins)
- **Analytics** — VO2max estimation, training load (ATL/CTL/TSB), HR zones, heatmaps (Pro)
- **AI Coaching** — GPT-powered recommendations, training plans, pacing, fatigue analysis (Pro)
- **Social** — Follow users, like/comment workouts, feed, challenges, leaderboards, achievements
- **Export** — GPX and CSV for every workout; GDPR data export (Article 20)
- **GDPR** — Consent management, right to erasure (Article 17), full data export

---

## Testing

```bash
# Backend (requires PostgreSQL running)
cd backend && pytest tests/ -v --cov=app

# Flutter
cd flutter_app && flutter test

# Docker build check
docker build --target production -t runnerup-api:test ./backend
```
