# Runner Up REST API Reference

**Base URL:** `https://api.runnerup.app/v1`  
**Auth:** `Authorization: Bearer <access_token>`  
**Format:** JSON

---

## Authentication

### Register
```http
POST /auth/register
{ "email": "user@example.com", "password": "pass123", "display_name": "Alex", "gdpr_consent": true }
```
**Response 201:** `{ access_token, refresh_token, expires_in, user }`

### Login
```http
POST /auth/login
{ "email": "user@example.com", "password": "pass123" }
```

### Google OAuth
```http
POST /auth/google
{ "id_token": "<google_id_token>", "device_id": "uuid" }
```

### Refresh Token
```http
POST /auth/refresh
{ "refresh_token": "<token>" }
```

### Logout
```http
POST /auth/logout
{ "refresh_token": "<token>" }
```

---

## Users

### Get Profile
```http
GET /users/me
```

### Update Profile
```http
PUT /users/me
{ "display_name": "Alex", "bio": "Runner", "age": 28, "weight_kg": 72, "units_metric": true }
```

### Export Data (GDPR Art. 20)
```http
GET /users/me/export
```

### Delete Account (GDPR Art. 17)
```http
DELETE /users/me
```

---

## Workouts

### List Workouts
```http
GET /workouts?activity_type=running&limit=20&offset=0&from_date=2025-01-01
```

### Create Workout
```http
POST /workouts
{
  "activity_type": "running",
  "started_at": "2025-05-14T06:30:00Z",
  "ended_at": "2025-05-14T07:00:00Z",
  "distance_km": 5.0, "duration_seconds": 1800, "calories": 280,
  "elevation_gain_m": 45, "avg_heart_rate": 142,
  "gps_track": [{"lat": 40.7128, "lng": -74.006, "alt": 10, "timestamp": "...", "speed": 11}],
  "laps": [{"lap_number": 1, "distance_km": 1.0, "duration_seconds": 360}],
  "visibility": "public", "local_id": "offline_uuid"
}
```

### Export GPX
```http
GET /workouts/{id}/export/gpx
```

### Export CSV
```http
GET /workouts/{id}/export/csv
```

### Like/Unlike
```http
POST /workouts/{id}/like
```

### Personal Records
```http
GET /workouts/records/personal?activity_type=running
```

---

## Analytics

### Dashboard Summary
```http
GET /analytics/summary
```
Returns: `all_time`, `this_week`, `this_month`, `streak_days`, `vo2max`

### Trends
```http
GET /analytics/trends?period=month&activity_type=running
```
`period`: `week` | `month` | `year`

### Heart Rate Zones
```http
GET /analytics/heart-rate-zones
```

### VO2 Max
```http
GET /analytics/vo2max
```

### Training Load (ATL/CTL/TSB)
```http
GET /analytics/training-load
```

### Heatmap (Pro)
```http
GET /analytics/heatmap?activity_type=running
```

---

## Social

### Feed
```http
GET /social/feed?limit=20&offset=0
```

### Follow/Unfollow
```http
POST /social/users/{user_id}/follow
```

### Comments
```http
GET  /social/workouts/{workout_id}/comments
POST /social/workouts/{workout_id}/comments  { "content": "Great run!" }
```

### Search
```http
GET /social/search?q=alex
```

---

## AI Coaching (Pro)

### Recommendations
```http
POST /ai/recommendations
{ "goal": "5K sub-25min", "available_days": 4 }
```

### Training Plan
```http
POST /ai/training-plan
{ "goal": "5K sub-22 min", "weeks": 8, "activity_type": "running", "current_fitness_level": "intermediate" }
```

### Pacing Advice
```http
POST /ai/pacing-advice
{ "target_distance_km": 10, "goal_time_seconds": 2700 }
```

### Fatigue Analysis
```http
GET /ai/fatigue
```

---

## Challenges

```http
GET  /challenges
POST /challenges/{id}/join
DELETE /challenges/{id}/leave
GET  /challenges/{id}/leaderboard
GET  /challenges/achievements/all
```

---

## Payments

```http
GET  /payments/pricing
GET  /payments/status
POST /payments/subscribe  { "tier": "pro_yearly", "payment_method_id": "pm_xxx" }
POST /payments/cancel
POST /payments/webhook    [Stripe webhook]
```

---

## Sync

```http
POST /sync/push  { "device_id": "uuid", "items": [...], "last_sync_at": "..." }
GET  /sync/pull?since=2025-01-01
GET  /sync/status
```

---

## Error Codes

| Code | Meaning |
|---|---|
| 400 | Bad request / validation error |
| 401 | Authentication required |
| 402 | Payment required |
| 403 | Forbidden (premium required) |
| 404 | Not found |
| 409 | Conflict (duplicate) |
| 429 | Rate limit exceeded |
| 500 | Server error |
