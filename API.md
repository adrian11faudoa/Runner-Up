# FitFlow API Documentation

**Base URL:** `https://api.fitflow.app/v1`  
**Auth:** Bearer JWT token in `Authorization` header  
**Format:** JSON  
**Interactive Docs:** `https://api.fitflow.app/docs` (Swagger UI)

---

## Authentication

All endpoints except `/auth/*` and `/health` require a valid JWT access token.

### Register

```http
POST /auth/register
Content-Type: application/json

{
  "email": "user@example.com",
  "password": "securepassword",
  "display_name": "Alex Rivera",
  "gdpr_consent": true,
  "ad_consent": true
}
```

**Response 201:**
```json
{
  "access_token": "eyJhbG...",
  "refresh_token": "dGhpcyBpc...",
  "token_type": "bearer",
  "expires_in": 1800,
  "user": {
    "id": "uuid",
    "email": "user@example.com",
    "display_name": "Alex Rivera",
    "subscription_tier": "free"
  }
}
```

---

### Login

```http
POST /auth/login
Content-Type: application/json

{ "email": "user@example.com", "password": "securepassword" }
```

---

### Google OAuth

```http
POST /auth/google
Content-Type: application/json

{ "id_token": "google_id_token_here", "device_id": "device_uuid" }
```

---

### Apple OAuth

```http
POST /auth/apple
Content-Type: application/json

{
  "identity_token": "apple_identity_token",
  "authorization_code": "apple_auth_code",
  "user_info": { "name": { "firstName": "Alex", "lastName": "Rivera" } }
}
```

---

### Refresh Token

```http
POST /auth/refresh
Content-Type: application/json

{ "refresh_token": "refresh_token_here" }
```

---

## Workouts

### List Workouts

```http
GET /workouts?activity_type=running&limit=20&offset=0&from_date=2025-01-01
Authorization: Bearer {token}
```

**Response 200:**
```json
[
  {
    "id": "uuid",
    "activity_type": "running",
    "title": "Morning Run",
    "distance_km": 10.2,
    "duration_seconds": 3134,
    "avg_pace_min_per_km": 5.07,
    "avg_speed_kmh": 11.7,
    "calories": 487,
    "elevation_gain_m": 85.0,
    "avg_heart_rate": 142,
    "steps": 12750,
    "started_at": "2025-05-14T06:30:00Z",
    "visibility": "public",
    "likes_count": 3,
    "ai_summary": "Great morning run...",
    "training_load": 62.4
  }
]
```

---

### Create Workout

```http
POST /workouts
Authorization: Bearer {token}
Content-Type: application/json

{
  "activity_type": "running",
  "started_at": "2025-05-14T06:30:00Z",
  "ended_at": "2025-05-14T07:22:14Z",
  "distance_km": 10.2,
  "duration_seconds": 3134,
  "calories": 487,
  "elevation_gain_m": 85.0,
  "avg_heart_rate": 142,
  "steps": 12750,
  "gps_track": [
    { "lat": 40.7128, "lng": -74.006, "alt": 10, "timestamp": "2025-05-14T06:30:00Z", "speed": 11.2 }
  ],
  "laps": [
    { "lap_number": 1, "distance_km": 1.0, "duration_seconds": 307, "avg_pace_min_per_km": 5.07 }
  ],
  "visibility": "public",
  "local_id": "offline_uuid_for_dedup"
}
```

---

### Export GPX

```http
GET /workouts/{id}/export/gpx
Authorization: Bearer {token}
```

Returns GPX file with GPS track, elevations, and heart rate extension.

---

### Export CSV

```http
GET /workouts/{id}/export/csv
Authorization: Bearer {token}
```

Returns CSV with columns: timestamp, latitude, longitude, altitude_m, speed_kmh, heart_rate

---

### Personal Records

```http
GET /workouts/records/personal?activity_type=running
Authorization: Bearer {token}
```

**Response:**
```json
{
  "longest_distance": 42.2,
  "fastest_pace": 4.23,
  "highest_elevation": 1240.0,
  "longest_duration": 14400,
  "most_calories": 2200
}
```

---

## Analytics

### Summary Dashboard

```http
GET /analytics/summary
Authorization: Bearer {token}
```

**Response:**
```json
{
  "all_time": { "workouts": 47, "distance_km": 384.2, "duration_seconds": 147600, "calories": 32840 },
  "this_week": { "workouts": 3, "distance_km": 24.4, "duration_seconds": 7200, "calories": 1200 },
  "this_month": { "workouts": 12, "distance_km": 98.0, "duration_seconds": 28800, "calories": 8400 },
  "streak_days": 12,
  "vo2max": 52.4,
  "subscription_tier": "free"
}
```

---

### Trends

```http
GET /analytics/trends?period=month&activity_type=running
Authorization: Bearer {token}
```

`period`: `week` | `month` | `year`

---

### VO2 Max Estimate

```http
GET /analytics/vo2max
Authorization: Bearer {token}
```

**Response:**
```json
{
  "vo2max": 52.4,
  "confidence": "medium",
  "method": "pace_based",
  "fitness_category": "Above Average"
}
```

---

### Training Load (ATL/CTL/TSB)

```http
GET /analytics/training-load
Authorization: Bearer {token}
```

**Response:**
```json
{
  "acute_training_load": 68.2,
  "chronic_training_load": 74.1,
  "training_stress_balance": 5.9,
  "form": "optimal",
  "daily_loads": [...]
}
```

---

### Heatmap (Pro only)

```http
GET /analytics/heatmap?activity_type=running
Authorization: Bearer {token}
```

Returns GPS point cloud for heatmap visualization. Returns `{"error": "premium_required"}` for free users.

---

## Social

### Activity Feed

```http
GET /social/feed?limit=20&offset=0
Authorization: Bearer {token}
```

Returns workouts from followed users + own workouts.

---

### Follow User

```http
POST /social/users/{user_id}/follow
Authorization: Bearer {token}
```

Toggle follow/unfollow. Returns `{ "following": true/false }`.

---

### Get Comments

```http
GET /social/workouts/{workout_id}/comments
Authorization: Bearer {token}
```

---

### Add Comment

```http
POST /social/workouts/{workout_id}/comments
Authorization: Bearer {token}
Content-Type: application/json

{ "content": "Great run! 💪" }
```

---

## AI Coaching (Pro only)

### Get Recommendations

```http
POST /ai/recommendations
Authorization: Bearer {token}
Content-Type: application/json

{
  "goal": "Run a sub-50 minute 10K",
  "available_days": 4,
  "preferred_activities": ["running"]
}
```

---

### Generate Training Plan

```http
POST /ai/training-plan
Authorization: Bearer {token}
Content-Type: application/json

{
  "goal": "5K in under 22 minutes",
  "weeks": 8,
  "activity_type": "running",
  "current_fitness_level": "intermediate"
}
```

---

### Pacing Advice

```http
POST /ai/pacing-advice
Authorization: Bearer {token}
Content-Type: application/json

{
  "target_distance_km": 10,
  "goal_time_seconds": 2700
}
```

---

### Fatigue Estimate

```http
GET /ai/fatigue
Authorization: Bearer {token}
```

---

## Payments

### Get Subscription Status

```http
GET /payments/status
Authorization: Bearer {token}
```

---

### Subscribe

```http
POST /payments/subscribe
Authorization: Bearer {token}
Content-Type: application/json

{
  "tier": "pro_yearly",
  "payment_method_id": "pm_stripe_payment_method_id"
}
```

---

### Cancel Subscription

```http
POST /payments/cancel
Authorization: Bearer {token}
```

Cancels at end of billing period.

---

### Pricing

```http
GET /payments/pricing
```

Public endpoint. Returns all plan details.

---

## Sync (Offline-First)

### Push Changes

```http
POST /sync/push
Authorization: Bearer {token}
Content-Type: application/json

{
  "device_id": "device_uuid",
  "last_sync_at": "2025-05-13T10:00:00Z",
  "items": [
    {
      "entity_type": "workout",
      "entity_id": "local_uuid",
      "operation": "create",
      "payload": { ...workout data... },
      "client_updated_at": "2025-05-14T07:00:00Z"
    }
  ]
}
```

---

### Pull Updates

```http
GET /sync/pull?since=2025-05-13T10:00:00Z
Authorization: Bearer {token}
```

Returns all server-side changes since timestamp.

---

## Error Responses

All errors return:
```json
{
  "detail": "Human-readable error message"
}
```

| Code | Meaning |
|---|---|
| 400 | Bad request / validation error |
| 401 | Authentication required |
| 402 | Payment required |
| 403 | Forbidden (premium required, or not your resource) |
| 404 | Resource not found |
| 409 | Conflict (duplicate) |
| 429 | Rate limit exceeded |
| 500 | Server error |

---

## Rate Limits

| Endpoint Group | Limit |
|---|---|
| Auth endpoints | 10 requests/minute |
| All other endpoints | 100 requests/minute |
| Authenticated users | 1000 requests/minute |

Rate limit headers:
```
X-RateLimit-Limit: 100
X-RateLimit-Remaining: 95
X-RateLimit-Reset: 1715680000
```
