"""
FitFlow Analytics API
Summary stats, trends, VO2max, training load, heatmaps
"""

from datetime import datetime, timedelta
from typing import Optional, List
from enum import Enum

from fastapi import APIRouter, Depends, Query
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, and_, extract, desc
from pydantic import BaseModel
import math

from app.core.database import get_db
from app.core.security import get_current_user
from app.models.models import Workout, User, ActivityType, WorkoutStatus, SubscriptionTier

router = APIRouter()


class TrendPeriod(str, Enum):
    WEEK = "week"
    MONTH = "month"
    YEAR = "year"


# ─────────────────────────────────────────────
# Dashboard Summary
# ─────────────────────────────────────────────
@router.get("/summary")
async def get_summary(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    now = datetime.utcnow()
    week_start = now - timedelta(days=now.weekday())
    month_start = now.replace(day=1)

    base = and_(
        Workout.user_id == current_user.id,
        Workout.status == WorkoutStatus.COMPLETED,
    )

    async def agg(extra_filter=None):
        f = base if extra_filter is None else and_(base, extra_filter)
        q = select(
            func.count(Workout.id).label("count"),
            func.coalesce(func.sum(Workout.distance_km), 0).label("distance"),
            func.coalesce(func.sum(Workout.duration_seconds), 0).label("duration"),
            func.coalesce(func.sum(Workout.calories), 0).label("calories"),
        ).where(f)
        r = await db.execute(q)
        row = r.one()
        return {
            "workouts": row.count,
            "distance_km": round(float(row.distance), 2),
            "duration_seconds": int(row.duration),
            "calories": int(row.calories),
        }

    return {
        "all_time": await agg(),
        "this_week": await agg(Workout.started_at >= week_start),
        "this_month": await agg(Workout.started_at >= month_start),
        "streak_days": await _compute_streak(current_user.id, db),
        "vo2max": current_user.vo2max_estimate,
        "subscription_tier": current_user.subscription_tier,
    }


async def _compute_streak(user_id, db: AsyncSession) -> int:
    """Compute current workout streak in days."""
    q = select(func.date(Workout.started_at)).where(
        Workout.user_id == user_id,
        Workout.status == WorkoutStatus.COMPLETED,
    ).distinct().order_by(desc(func.date(Workout.started_at))).limit(90)
    result = await db.execute(q)
    dates = [row[0] for row in result.all()]

    if not dates:
        return 0

    streak = 0
    today = datetime.utcnow().date()
    expected = today

    for d in dates:
        if d == expected:
            streak += 1
            expected = d - timedelta(days=1)
        elif d == today - timedelta(days=1) and streak == 0:
            # Allow yesterday to count
            streak = 1
            expected = d - timedelta(days=1)
        else:
            break

    return streak


# ─────────────────────────────────────────────
# Trends (weekly/monthly/yearly)
# ─────────────────────────────────────────────
@router.get("/trends")
async def get_trends(
    period: TrendPeriod = TrendPeriod.MONTH,
    activity_type: Optional[ActivityType] = None,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    now = datetime.utcnow()

    if period == TrendPeriod.WEEK:
        start = now - timedelta(weeks=12)
        group_expr = func.date_trunc("week", Workout.started_at)
        label = "week"
    elif period == TrendPeriod.MONTH:
        start = now - timedelta(days=365)
        group_expr = func.date_trunc("month", Workout.started_at)
        label = "month"
    else:
        start = now - timedelta(days=365 * 3)
        group_expr = func.date_trunc("year", Workout.started_at)
        label = "year"

    filters = and_(
        Workout.user_id == current_user.id,
        Workout.status == WorkoutStatus.COMPLETED,
        Workout.started_at >= start,
    )
    if activity_type:
        filters = and_(filters, Workout.activity_type == activity_type)

    q = select(
        group_expr.label("period"),
        func.count(Workout.id).label("count"),
        func.coalesce(func.sum(Workout.distance_km), 0).label("distance_km"),
        func.coalesce(func.sum(Workout.duration_seconds), 0).label("duration_seconds"),
        func.coalesce(func.sum(Workout.calories), 0).label("calories"),
        func.coalesce(func.avg(Workout.avg_pace_min_per_km), 0).label("avg_pace"),
        func.coalesce(func.avg(Workout.avg_heart_rate), 0).label("avg_hr"),
    ).where(filters).group_by(group_expr).order_by(group_expr)

    result = await db.execute(q)
    rows = result.all()

    return {
        "period_type": label,
        "data": [
            {
                "period": str(row.period)[:10] if row.period else None,
                "workouts": row.count,
                "distance_km": round(float(row.distance_km), 2),
                "duration_seconds": int(row.duration_seconds),
                "calories": int(row.calories),
                "avg_pace_min_per_km": round(float(row.avg_pace), 2) if row.avg_pace else None,
                "avg_heart_rate": round(float(row.avg_hr)) if row.avg_hr else None,
            }
            for row in rows
        ],
    }


# ─────────────────────────────────────────────
# Heart Rate Zones
# ─────────────────────────────────────────────
@router.get("/heart-rate-zones")
async def get_heart_rate_zones(
    workout_id: Optional[str] = None,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    max_hr = 220 - (current_user.age or 30)
    zones = [
        {"name": "Zone 1 - Recovery",     "min_pct": 50, "max_pct": 60, "color": "#6B7280"},
        {"name": "Zone 2 - Aerobic",      "min_pct": 60, "max_pct": 70, "color": "#3B82F6"},
        {"name": "Zone 3 - Tempo",        "min_pct": 70, "max_pct": 80, "color": "#10B981"},
        {"name": "Zone 4 - Threshold",    "min_pct": 80, "max_pct": 90, "color": "#F59E0B"},
        {"name": "Zone 5 - Max Effort",   "min_pct": 90, "max_pct": 100, "color": "#EF4444"},
    ]
    for z in zones:
        z["min_bpm"] = int(max_hr * z["min_pct"] / 100)
        z["max_bpm"] = int(max_hr * z["max_pct"] / 100)
    return {"max_hr_estimate": max_hr, "zones": zones}


# ─────────────────────────────────────────────
# VO2 Max Estimation (Fitness Score)
# ─────────────────────────────────────────────
@router.get("/vo2max")
async def get_vo2max(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """
    Estimate VO2 max using Cooper/Jack Daniels formula based on recent race-effort runs.
    VO2max = 15 * (HRmax / HRrest)  (simplified Uth–Sørensen–Overgaard–Pedersen formula)
    Or from pace: VO2max ≈ -4.60 + 0.182258 * (speed_m_per_min) + 0.000104 * (speed²)
    """
    q = select(Workout).where(
        Workout.user_id == current_user.id,
        Workout.status == WorkoutStatus.COMPLETED,
        Workout.activity_type == ActivityType.RUNNING,
        Workout.distance_km >= 1.5,
    ).order_by(desc(Workout.started_at)).limit(5)

    result = await db.execute(q)
    recent_runs = result.scalars().all()

    if not recent_runs:
        return {"vo2max": current_user.vo2max_estimate, "confidence": "low", "method": "none"}

    # Use best pace (lowest min/km) for estimation
    best = min(recent_runs, key=lambda w: w.avg_pace_min_per_km or 999)
    speed_m_min = (best.distance_km * 1000) / (best.duration_seconds / 60)

    vo2max = round(-4.60 + 0.182258 * speed_m_min + 0.000104 * (speed_m_min ** 2), 1)
    vo2max = max(20, min(90, vo2max))  # Clamp to realistic range

    return {
        "vo2max": vo2max,
        "confidence": "medium",
        "method": "pace_based",
        "based_on_workout_id": str(best.id),
        "fitness_category": _vo2max_category(vo2max, current_user.age or 30, current_user.gender),
    }


def _vo2max_category(vo2max: float, age: int, gender: str) -> str:
    if vo2max < 30: return "Poor"
    if vo2max < 38: return "Below Average"
    if vo2max < 46: return "Average"
    if vo2max < 54: return "Above Average"
    if vo2max < 62: return "Excellent"
    return "Superior"


# ─────────────────────────────────────────────
# Training Load & Recovery
# ─────────────────────────────────────────────
@router.get("/training-load")
async def get_training_load(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """
    Acute Training Load (ATL) vs Chronic Training Load (CTL).
    ATL = 7-day rolling average TRIMP
    CTL = 42-day rolling average TRIMP
    TSB (Form) = CTL - ATL
    """
    forty_two_days_ago = datetime.utcnow() - timedelta(days=42)

    q = select(
        func.date(Workout.started_at).label("date"),
        func.coalesce(func.sum(Workout.training_load), 0).label("daily_load"),
    ).where(
        Workout.user_id == current_user.id,
        Workout.status == WorkoutStatus.COMPLETED,
        Workout.started_at >= forty_two_days_ago,
    ).group_by(func.date(Workout.started_at)).order_by(func.date(Workout.started_at))

    result = await db.execute(q)
    rows = result.all()

    daily = {str(r.date): float(r.daily_load) for r in rows}

    atl_loads = [daily.get(str((datetime.utcnow() - timedelta(days=i)).date()), 0) for i in range(7)]
    ctl_loads = [daily.get(str((datetime.utcnow() - timedelta(days=i)).date()), 0) for i in range(42)]

    atl = round(sum(atl_loads) / 7, 1)
    ctl = round(sum(ctl_loads) / 42, 1)
    tsb = round(ctl - atl, 1)

    return {
        "acute_training_load": atl,
        "chronic_training_load": ctl,
        "training_stress_balance": tsb,
        "form": "peak" if tsb > 10 else "tired" if tsb < -20 else "optimal",
        "daily_loads": [
            {
                "date": str((datetime.utcnow() - timedelta(days=i)).date()),
                "load": daily.get(str((datetime.utcnow() - timedelta(days=i)).date()), 0)
            }
            for i in range(42, -1, -1)
        ],
    }


# ─────────────────────────────────────────────
# Pace Chart (for a specific workout)
# ─────────────────────────────────────────────
@router.get("/workout/{workout_id}/pace-chart")
async def get_pace_chart(
    workout_id: str,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    q = select(Workout).where(Workout.id == workout_id, Workout.user_id == current_user.id)
    result = await db.execute(q)
    workout = result.scalar_one_or_none()

    if not workout or not workout.gps_track:
        return {"points": []}

    points = workout.gps_track
    chart_points = []
    distance_acc = 0.0

    for i in range(1, len(points)):
        prev, curr = points[i - 1], points[i]
        # Haversine distance
        dlat = math.radians(curr["lat"] - prev["lat"])
        dlng = math.radians(curr["lng"] - prev["lng"])
        a = math.sin(dlat / 2) ** 2 + math.cos(math.radians(prev["lat"])) * math.cos(math.radians(curr["lat"])) * math.sin(dlng / 2) ** 2
        dist_km = 2 * 6371 * math.asin(math.sqrt(a))
        distance_acc += dist_km

        chart_points.append({
            "distance_km": round(distance_acc, 3),
            "speed_kmh": curr.get("speed"),
            "altitude_m": curr.get("alt"),
            "heart_rate": curr.get("heart_rate"),
        })

    return {"points": chart_points[::5]}  # Sample every 5th point


# ─────────────────────────────────────────────
# Heatmap data (GPS points for all workouts)
# Premium only
# ─────────────────────────────────────────────
@router.get("/heatmap")
async def get_heatmap(
    activity_type: Optional[ActivityType] = None,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    if current_user.subscription_tier == SubscriptionTier.FREE:
        return {"error": "premium_required", "message": "Heatmap requires Pro subscription"}

    filters = [Workout.user_id == current_user.id, Workout.status == WorkoutStatus.COMPLETED]
    if activity_type:
        filters.append(Workout.activity_type == activity_type)

    q = select(Workout.gps_track).where(*filters).limit(50)
    result = await db.execute(q)
    rows = result.scalars().all()

    points = []
    for track in rows:
        if track:
            for pt in track[::10]:  # Every 10th GPS point
                if pt.get("lat") and pt.get("lng"):
                    points.append({"lat": pt["lat"], "lng": pt["lng"]})

    return {"points": points, "count": len(points)}
