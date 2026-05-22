"""
FitFlow Workouts API
Full CRUD + GPX/CSV export + personal records
"""

from datetime import datetime
from typing import Optional, List
from uuid import UUID
import io
import csv

from fastapi import APIRouter, Depends, HTTPException, Query, Response
from fastapi.responses import StreamingResponse
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, and_, desc
from pydantic import BaseModel
import gpxpy
import gpxpy.gpx

from app.core.database import get_db
from app.core.security import get_current_user
from app.models.models import Workout, User, WorkoutLike, ActivityType, WorkoutStatus, SocialVisibility
from app.tasks.workout_tasks import process_workout_completion

router = APIRouter()


# ─────────────────────────────────────────────
# Schemas
# ─────────────────────────────────────────────
class GpsPoint(BaseModel):
    lat: float
    lng: float
    alt: Optional[float] = None
    timestamp: str
    speed: Optional[float] = None
    heart_rate: Optional[int] = None

class LapData(BaseModel):
    lap_number: int
    distance_km: float
    duration_seconds: int
    avg_pace_min_per_km: Optional[float] = None
    avg_heart_rate: Optional[int] = None

class WorkoutCreate(BaseModel):
    activity_type: ActivityType
    title: Optional[str] = None
    notes: Optional[str] = None
    started_at: datetime
    ended_at: Optional[datetime] = None
    distance_km: float = 0.0
    duration_seconds: int = 0
    calories: int = 0
    elevation_gain_m: float = 0.0
    elevation_loss_m: float = 0.0
    avg_heart_rate: Optional[int] = None
    max_heart_rate: Optional[int] = None
    steps: Optional[int] = None
    avg_cadence: Optional[float] = None
    gps_track: Optional[List[dict]] = None
    laps: Optional[List[dict]] = None
    visibility: SocialVisibility = SocialVisibility.PUBLIC
    device_id: Optional[str] = None
    local_id: Optional[str] = None

class WorkoutUpdate(BaseModel):
    title: Optional[str] = None
    notes: Optional[str] = None
    visibility: Optional[SocialVisibility] = None

class WorkoutResponse(BaseModel):
    id: str
    activity_type: str
    status: str
    title: Optional[str]
    distance_km: float
    duration_seconds: int
    avg_pace_min_per_km: Optional[float]
    avg_speed_kmh: Optional[float]
    calories: int
    elevation_gain_m: float
    avg_heart_rate: Optional[int]
    steps: Optional[int]
    started_at: datetime
    ended_at: Optional[datetime]
    visibility: str
    likes_count: int
    comments_count: int
    start_lat: Optional[float]
    start_lng: Optional[float]
    ai_summary: Optional[str]
    training_load: Optional[float]

    class Config:
        from_attributes = True


def compute_pace_and_speed(workout: Workout):
    if workout.duration_seconds > 0 and workout.distance_km > 0:
        hours = workout.duration_seconds / 3600
        workout.avg_speed_kmh = round(workout.distance_km / hours, 2)
        workout.avg_pace_min_per_km = round((workout.duration_seconds / 60) / workout.distance_km, 2)


# ─────────────────────────────────────────────
# List Workouts
# ─────────────────────────────────────────────
@router.get("", response_model=List[WorkoutResponse])
async def list_workouts(
    activity_type: Optional[ActivityType] = None,
    from_date: Optional[datetime] = None,
    to_date: Optional[datetime] = None,
    limit: int = Query(20, le=100),
    offset: int = 0,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    q = select(Workout).where(
        Workout.user_id == current_user.id,
        Workout.status == WorkoutStatus.COMPLETED
    )
    if activity_type:
        q = q.where(Workout.activity_type == activity_type)
    if from_date:
        q = q.where(Workout.started_at >= from_date)
    if to_date:
        q = q.where(Workout.started_at <= to_date)

    q = q.order_by(desc(Workout.started_at)).limit(limit).offset(offset)
    result = await db.execute(q)
    return result.scalars().all()


# ─────────────────────────────────────────────
# Create Workout
# ─────────────────────────────────────────────
@router.post("", response_model=WorkoutResponse, status_code=201)
async def create_workout(
    payload: WorkoutCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    # Check for duplicate local_id (offline sync deduplication)
    if payload.local_id:
        result = await db.execute(
            select(Workout).where(
                Workout.user_id == current_user.id,
                Workout.local_id == payload.local_id,
            )
        )
        existing = result.scalar_one_or_none()
        if existing:
            return existing

    workout = Workout(
        user_id=current_user.id,
        status=WorkoutStatus.COMPLETED if payload.ended_at else WorkoutStatus.IN_PROGRESS,
        **payload.model_dump(exclude_none=False)
    )

    # Extract GPS bounding box
    if payload.gps_track and len(payload.gps_track) > 0:
        workout.start_lat = payload.gps_track[0].get("lat")
        workout.start_lng = payload.gps_track[0].get("lng")
        workout.end_lat = payload.gps_track[-1].get("lat")
        workout.end_lng = payload.gps_track[-1].get("lng")

    compute_pace_and_speed(workout)
    db.add(workout)
    await db.commit()
    await db.refresh(workout)

    # Trigger async post-processing (achievements, stats update, AI summary)
    if workout.status == WorkoutStatus.COMPLETED:
        process_workout_completion.delay(str(workout.id), str(current_user.id))

    return workout


# ─────────────────────────────────────────────
# Get Workout
# ─────────────────────────────────────────────
@router.get("/{workout_id}")
async def get_workout(
    workout_id: UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(select(Workout).where(Workout.id == workout_id))
    workout = result.scalar_one_or_none()
    if not workout:
        raise HTTPException(404, "Workout not found")

    # Visibility check
    if workout.user_id != current_user.id and workout.visibility == SocialVisibility.PRIVATE:
        raise HTTPException(403, "This workout is private")

    return workout


# ─────────────────────────────────────────────
# Update Workout
# ─────────────────────────────────────────────
@router.patch("/{workout_id}", response_model=WorkoutResponse)
async def update_workout(
    workout_id: UUID,
    payload: WorkoutUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(select(Workout).where(Workout.id == workout_id))
    workout = result.scalar_one_or_none()
    if not workout or workout.user_id != current_user.id:
        raise HTTPException(404, "Workout not found")

    for field, value in payload.model_dump(exclude_none=True).items():
        setattr(workout, field, value)

    await db.commit()
    await db.refresh(workout)
    return workout


# ─────────────────────────────────────────────
# Delete Workout
# ─────────────────────────────────────────────
@router.delete("/{workout_id}", status_code=204)
async def delete_workout(
    workout_id: UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(select(Workout).where(Workout.id == workout_id))
    workout = result.scalar_one_or_none()
    if not workout or workout.user_id != current_user.id:
        raise HTTPException(404, "Workout not found")

    await db.delete(workout)
    await db.commit()


# ─────────────────────────────────────────────
# Export: GPX
# ─────────────────────────────────────────────
@router.get("/{workout_id}/export/gpx")
async def export_gpx(
    workout_id: UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(select(Workout).where(Workout.id == workout_id))
    workout = result.scalar_one_or_none()
    if not workout or workout.user_id != current_user.id:
        raise HTTPException(404, "Workout not found")

    gpx = gpxpy.gpx.GPX()
    track = gpxpy.gpx.GPXTrack()
    track.name = workout.title or f"{workout.activity_type} - {workout.started_at.date()}"
    gpx.tracks.append(track)
    segment = gpxpy.gpx.GPXTrackSegment()
    track.segments.append(segment)

    if workout.gps_track:
        for pt in workout.gps_track:
            point = gpxpy.gpx.GPXTrackPoint(
                latitude=pt["lat"],
                longitude=pt["lng"],
                elevation=pt.get("alt"),
                time=datetime.fromisoformat(pt["timestamp"]) if pt.get("timestamp") else None,
            )
            if pt.get("heart_rate"):
                point.extensions.append({"hr": pt["heart_rate"]})
            segment.points.append(point)

    gpx_xml = gpx.to_xml()
    filename = f"fitflow_{workout.activity_type}_{workout.started_at.date()}.gpx"

    return StreamingResponse(
        io.BytesIO(gpx_xml.encode()),
        media_type="application/gpx+xml",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )


# ─────────────────────────────────────────────
# Export: CSV
# ─────────────────────────────────────────────
@router.get("/{workout_id}/export/csv")
async def export_csv(
    workout_id: UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(select(Workout).where(Workout.id == workout_id))
    workout = result.scalar_one_or_none()
    if not workout or workout.user_id != current_user.id:
        raise HTTPException(404, "Workout not found")

    output = io.StringIO()
    writer = csv.writer(output)

    if workout.gps_track:
        writer.writerow(["timestamp", "latitude", "longitude", "altitude_m", "speed_kmh", "heart_rate"])
        for pt in workout.gps_track:
            writer.writerow([
                pt.get("timestamp", ""),
                pt.get("lat", ""),
                pt.get("lng", ""),
                pt.get("alt", ""),
                pt.get("speed", ""),
                pt.get("heart_rate", ""),
            ])
    else:
        writer.writerow(["field", "value"])
        writer.writerow(["activity_type", workout.activity_type])
        writer.writerow(["distance_km", workout.distance_km])
        writer.writerow(["duration_seconds", workout.duration_seconds])
        writer.writerow(["calories", workout.calories])
        writer.writerow(["avg_pace_min_per_km", workout.avg_pace_min_per_km])

    output.seek(0)
    filename = f"fitflow_{workout.activity_type}_{workout.started_at.date()}.csv"

    return StreamingResponse(
        io.BytesIO(output.read().encode()),
        media_type="text/csv",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )


# ─────────────────────────────────────────────
# Like / Unlike
# ─────────────────────────────────────────────
@router.post("/{workout_id}/like", status_code=200)
async def toggle_like(
    workout_id: UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(select(Workout).where(Workout.id == workout_id))
    workout = result.scalar_one_or_none()
    if not workout:
        raise HTTPException(404, "Workout not found")

    like_result = await db.execute(
        select(WorkoutLike).where(
            WorkoutLike.workout_id == workout_id,
            WorkoutLike.user_id == current_user.id,
        )
    )
    existing_like = like_result.scalar_one_or_none()

    if existing_like:
        await db.delete(existing_like)
        workout.likes_count = max(0, workout.likes_count - 1)
        liked = False
    else:
        db.add(WorkoutLike(workout_id=workout_id, user_id=current_user.id))
        workout.likes_count += 1
        liked = True

    await db.commit()
    return {"liked": liked, "likes_count": workout.likes_count}


# ─────────────────────────────────────────────
# Personal Records
# ─────────────────────────────────────────────
@router.get("/records/personal")
async def get_personal_records(
    activity_type: Optional[ActivityType] = None,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    base = and_(
        Workout.user_id == current_user.id,
        Workout.status == WorkoutStatus.COMPLETED,
    )
    if activity_type:
        base = and_(base, Workout.activity_type == activity_type)

    records = {}

    for metric, col in [
        ("longest_distance", Workout.distance_km),
        ("fastest_pace", Workout.avg_pace_min_per_km),
        ("highest_elevation", Workout.elevation_gain_m),
        ("longest_duration", Workout.duration_seconds),
        ("most_calories", Workout.calories),
    ]:
        if metric == "fastest_pace":
            q = select(func.min(col)).where(base, col.isnot(None))
        else:
            q = select(func.max(col)).where(base, col.isnot(None))
        result = await db.execute(q)
        records[metric] = result.scalar()

    return records
