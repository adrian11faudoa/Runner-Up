"""
FitFlow Sync API
Offline-first sync: push local changes, pull server updates
"""

from datetime import datetime
from typing import List, Optional
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, and_
from pydantic import BaseModel

from app.core.database import get_db
from app.core.security import get_current_user
from app.models.models import Workout, User, SyncQueue, WorkoutStatus

router = APIRouter()


class SyncPushItem(BaseModel):
    entity_type: str  # "workout", "profile"
    entity_id: str    # local_id
    operation: str    # "create", "update", "delete"
    payload: Optional[dict] = None
    client_updated_at: datetime


class SyncPushRequest(BaseModel):
    device_id: str
    items: List[SyncPushItem]
    last_sync_at: Optional[datetime] = None


class SyncPushResponse(BaseModel):
    processed: int
    errors: List[dict]
    server_time: datetime
    conflict_ids: List[str]


# ── Push: client → server ──────────────────────────────────────
@router.post("/push", response_model=SyncPushResponse)
async def sync_push(
    payload: SyncPushRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    processed = 0
    errors = []
    conflict_ids = []

    for item in payload.items:
        try:
            if item.entity_type == "workout":
                await _sync_workout(item, current_user, db, conflict_ids)
            elif item.entity_type == "profile":
                await _sync_profile(item, current_user, db)
            processed += 1
        except Exception as e:
            errors.append({"entity_id": item.entity_id, "error": str(e)})

    await db.commit()
    return SyncPushResponse(
        processed=processed,
        errors=errors,
        server_time=datetime.utcnow(),
        conflict_ids=conflict_ids,
    )


async def _sync_workout(
    item: SyncPushItem, user: User, db: AsyncSession, conflict_ids: list
):
    if item.operation == "create":
        # Check if already synced (idempotent)
        result = await db.execute(
            select(Workout).where(
                Workout.user_id == user.id,
                Workout.local_id == item.entity_id,
            )
        )
        existing = result.scalar_one_or_none()
        if existing:
            return  # Already synced, skip

        data = item.payload or {}
        workout = Workout(
            user_id=user.id,
            local_id=item.entity_id,
            status=WorkoutStatus.COMPLETED,
            activity_type=data.get("activity_type", "running"),
            started_at=datetime.fromisoformat(data.get("started_at", datetime.utcnow().isoformat())),
            ended_at=datetime.fromisoformat(data["ended_at"]) if data.get("ended_at") else None,
            distance_km=data.get("distance_km", 0),
            duration_seconds=data.get("duration_seconds", 0),
            calories=data.get("calories", 0),
            elevation_gain_m=data.get("elevation_gain_m", 0),
            avg_pace_min_per_km=data.get("avg_pace_min_per_km"),
            avg_speed_kmh=data.get("avg_speed_kmh"),
            avg_heart_rate=data.get("avg_heart_rate"),
            max_heart_rate=data.get("max_heart_rate"),
            steps=data.get("steps"),
            gps_track=data.get("gps_track"),
            laps=data.get("laps"),
            synced_at=datetime.utcnow(),
        )
        if data.get("gps_track") and len(data["gps_track"]) > 0:
            workout.start_lat = data["gps_track"][0].get("lat")
            workout.start_lng = data["gps_track"][0].get("lng")
        db.add(workout)

    elif item.operation == "update":
        result = await db.execute(
            select(Workout).where(
                Workout.user_id == user.id,
                Workout.local_id == item.entity_id,
            )
        )
        workout = result.scalar_one_or_none()
        if not workout:
            return

        # Conflict detection: server modified more recently than client
        if workout.updated_at and item.client_updated_at:
            if workout.updated_at > item.client_updated_at:
                conflict_ids.append(item.entity_id)
                return  # Server wins

        data = item.payload or {}
        for field in ["title", "notes", "visibility"]:
            if field in data:
                setattr(workout, field, data[field])

    elif item.operation == "delete":
        result = await db.execute(
            select(Workout).where(
                Workout.user_id == user.id,
                Workout.local_id == item.entity_id,
            )
        )
        workout = result.scalar_one_or_none()
        if workout:
            await db.delete(workout)


async def _sync_profile(item: SyncPushItem, user: User, db: AsyncSession):
    if item.operation == "update":
        data = item.payload or {}
        for field in ["display_name", "bio", "weight_kg", "height_cm", "age",
                       "units_metric", "voice_coaching_enabled", "auto_pause_enabled"]:
            if field in data:
                setattr(user, field, data[field])


# ── Pull: server → client ─────────────────────────────────────
@router.get("/pull")
async def sync_pull(
    since: Optional[datetime] = None,
    device_id: Optional[str] = None,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    filters = [
        Workout.user_id == current_user.id,
        Workout.status == WorkoutStatus.COMPLETED,
    ]
    if since:
        filters.append(Workout.updated_at >= since)

    result = await db.execute(
        select(Workout).where(and_(*filters)).order_by(Workout.updated_at.desc()).limit(200)
    )
    workouts = result.scalars().all()

    return {
        "server_time": datetime.utcnow().isoformat(),
        "workouts": [
            {
                "id": str(w.id),
                "local_id": w.local_id,
                "activity_type": w.activity_type,
                "started_at": w.started_at.isoformat(),
                "ended_at": w.ended_at.isoformat() if w.ended_at else None,
                "distance_km": w.distance_km,
                "duration_seconds": w.duration_seconds,
                "calories": w.calories,
                "elevation_gain_m": w.elevation_gain_m,
                "avg_pace_min_per_km": w.avg_pace_min_per_km,
                "avg_heart_rate": w.avg_heart_rate,
                "steps": w.steps,
                "title": w.title,
                "notes": w.notes,
                "visibility": w.visibility,
                "likes_count": w.likes_count,
                "ai_summary": w.ai_summary,
                "has_gps": bool(w.gps_track),
                "start_lat": w.start_lat,
                "start_lng": w.start_lng,
                "updated_at": w.updated_at.isoformat() if w.updated_at else None,
            }
            for w in workouts
        ],
        "profile": {
            "id": str(current_user.id),
            "display_name": current_user.display_name,
            "subscription_tier": current_user.subscription_tier,
            "total_workouts": current_user.total_workouts,
            "total_distance_km": current_user.total_distance_km,
            "vo2max_estimate": current_user.vo2max_estimate,
            "updated_at": current_user.updated_at.isoformat() if current_user.updated_at else None,
        },
    }


# ── Sync Status ───────────────────────────────────────────────
@router.get("/status")
async def sync_status(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(
        select(Workout).where(
            Workout.user_id == current_user.id,
            Workout.synced_at.is_(None),
        )
    )
    unsynced = result.scalars().all()

    return {
        "unsynced_count": len(unsynced),
        "last_sync": current_user.last_active_at,
        "server_time": datetime.utcnow(),
    }
