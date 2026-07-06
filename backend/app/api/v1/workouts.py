"""Runner Up Workouts API"""
import io, csv
from datetime import datetime
from typing import Optional, List
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Query
from fastapi.responses import StreamingResponse
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, and_, desc
from pydantic import BaseModel
import gpxpy, gpxpy.gpx
from app.core.database import get_db
from app.core.security import get_current_user
from app.models.models import Workout, User, WorkoutLike, ActivityType, WorkoutStatus, SocialVisibility

router = APIRouter()

class WorkoutCreate(BaseModel):
    activity_type: ActivityType; title: Optional[str]=None; notes: Optional[str]=None
    started_at: datetime; ended_at: Optional[datetime]=None
    distance_km: float=0.0; duration_seconds: int=0; calories: int=0
    elevation_gain_m: float=0.0; elevation_loss_m: float=0.0
    avg_heart_rate: Optional[int]=None; max_heart_rate: Optional[int]=None
    steps: Optional[int]=None; avg_cadence: Optional[float]=None
    gps_track: Optional[List[dict]]=None; laps: Optional[List[dict]]=None
    visibility: SocialVisibility=SocialVisibility.PUBLIC
    device_id: Optional[str]=None; local_id: Optional[str]=None

@router.get("")
async def list_workouts(activity_type: Optional[ActivityType]=None, from_date: Optional[datetime]=None, to_date: Optional[datetime]=None, limit: int=Query(20,le=100), offset: int=0, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    q = select(Workout).where(Workout.user_id==current_user.id, Workout.status==WorkoutStatus.COMPLETED)
    if activity_type: q=q.where(Workout.activity_type==activity_type)
    if from_date: q=q.where(Workout.started_at>=from_date)
    if to_date: q=q.where(Workout.started_at<=to_date)
    return (await db.execute(q.order_by(desc(Workout.started_at)).limit(limit).offset(offset))).scalars().all()

@router.post("", status_code=201)
async def create_workout(payload: WorkoutCreate, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    if payload.local_id:
        existing=(await db.execute(select(Workout).where(Workout.user_id==current_user.id,Workout.local_id==payload.local_id))).scalar_one_or_none()
        if existing: return existing
    data=payload.model_dump()
    w=Workout(user_id=current_user.id, status=WorkoutStatus.COMPLETED if payload.ended_at else WorkoutStatus.IN_PROGRESS, **data)
    if w.duration_seconds>0 and w.distance_km>0:
        w.avg_speed_kmh=round(w.distance_km/(w.duration_seconds/3600),2)
        if not w.avg_pace_min_per_km: w.avg_pace_min_per_km=round((w.duration_seconds/60)/w.distance_km,2)
    if payload.gps_track and len(payload.gps_track)>0:
        w.start_lat=payload.gps_track[0].get("lat"); w.start_lng=payload.gps_track[0].get("lng")
    db.add(w); await db.commit(); await db.refresh(w)
    if w.status==WorkoutStatus.COMPLETED:
        from app.tasks.workout_tasks import process_workout_completion
        process_workout_completion.delay(str(w.id),str(current_user.id))
    return w

@router.get("/records/personal")
async def get_records(activity_type: Optional[ActivityType]=None, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    base=and_(Workout.user_id==current_user.id,Workout.status==WorkoutStatus.COMPLETED)
    if activity_type: base=and_(base,Workout.activity_type==activity_type)
    records={}
    for metric,col,agg in [("longest_distance",Workout.distance_km,func.max),("fastest_pace",Workout.avg_pace_min_per_km,func.min),("highest_elevation",Workout.elevation_gain_m,func.max),("longest_duration",Workout.duration_seconds,func.max),("most_calories",Workout.calories,func.max)]:
        records[metric]=(await db.execute(select(agg(col)).where(base,col.isnot(None)))).scalar()
    return records

@router.get("/{workout_id}")
async def get_workout(workout_id: UUID, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    w=(await db.execute(select(Workout).where(Workout.id==workout_id))).scalar_one_or_none()
    if not w: raise HTTPException(404,"Not found")
    if w.user_id!=current_user.id and w.visibility==SocialVisibility.PRIVATE: raise HTTPException(403,"Private")
    return w

@router.patch("/{workout_id}")
async def update_workout(workout_id: UUID, title: Optional[str]=None, notes: Optional[str]=None, visibility: Optional[SocialVisibility]=None, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    w=(await db.execute(select(Workout).where(Workout.id==workout_id))).scalar_one_or_none()
    if not w or w.user_id!=current_user.id: raise HTTPException(404,"Not found")
    if title is not None: w.title=title
    if notes is not None: w.notes=notes
    if visibility is not None: w.visibility=visibility
    await db.commit(); return w

@router.delete("/{workout_id}", status_code=204)
async def delete_workout(workout_id: UUID, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    w=(await db.execute(select(Workout).where(Workout.id==workout_id))).scalar_one_or_none()
    if not w or w.user_id!=current_user.id: raise HTTPException(404,"Not found")
    await db.delete(w); await db.commit()

@router.get("/{workout_id}/export/gpx")
async def export_gpx(workout_id: UUID, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    w=(await db.execute(select(Workout).where(Workout.id==workout_id))).scalar_one_or_none()
    if not w or w.user_id!=current_user.id: raise HTTPException(404,"Not found")
    gpx=gpxpy.gpx.GPX(); track=gpxpy.gpx.GPXTrack(); track.name=w.title or f"{w.activity_type}_{w.started_at.date()}"; gpx.tracks.append(track); seg=gpxpy.gpx.GPXTrackSegment(); track.segments.append(seg)
    if w.gps_track:
        for pt in w.gps_track: seg.points.append(gpxpy.gpx.GPXTrackPoint(latitude=pt["lat"],longitude=pt["lng"],elevation=pt.get("alt"),time=datetime.fromisoformat(pt["timestamp"]) if pt.get("timestamp") else None))
    fn=f"runnerup_{w.activity_type}_{w.started_at.date()}.gpx"
    return StreamingResponse(io.BytesIO(gpx.to_xml().encode()),media_type="application/gpx+xml",headers={"Content-Disposition":f'attachment; filename="{fn}"'})

@router.get("/{workout_id}/export/csv")
async def export_csv(workout_id: UUID, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    w=(await db.execute(select(Workout).where(Workout.id==workout_id))).scalar_one_or_none()
    if not w or w.user_id!=current_user.id: raise HTTPException(404,"Not found")
    out=io.StringIO(); writer=csv.writer(out)
    if w.gps_track:
        writer.writerow(["timestamp","latitude","longitude","altitude_m","speed_kmh","heart_rate"])
        for pt in w.gps_track: writer.writerow([pt.get("timestamp",""),pt.get("lat",""),pt.get("lng",""),pt.get("alt",""),pt.get("speed",""),pt.get("heart_rate","")])
    else:
        writer.writerow(["field","value"]); writer.writerow(["distance_km",w.distance_km]); writer.writerow(["duration_seconds",w.duration_seconds]); writer.writerow(["calories",w.calories])
    out.seek(0); fn=f"runnerup_{w.activity_type}_{w.started_at.date()}.csv"
    return StreamingResponse(io.BytesIO(out.read().encode()),media_type="text/csv",headers={"Content-Disposition":f'attachment; filename="{fn}"'})

@router.post("/{workout_id}/like")
async def toggle_like(workout_id: UUID, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    w=(await db.execute(select(Workout).where(Workout.id==workout_id))).scalar_one_or_none()
    if not w: raise HTTPException(404,"Not found")
    existing=(await db.execute(select(WorkoutLike).where(WorkoutLike.workout_id==workout_id,WorkoutLike.user_id==current_user.id))).scalar_one_or_none()
    if existing:
        await db.delete(existing); w.likes_count=max(0,w.likes_count-1); await db.commit(); return {"liked":False,"likes_count":w.likes_count}
    db.add(WorkoutLike(workout_id=workout_id,user_id=current_user.id)); w.likes_count+=1; await db.commit(); return {"liked":True,"likes_count":w.likes_count}
