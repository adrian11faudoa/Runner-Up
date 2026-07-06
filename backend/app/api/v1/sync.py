"""Runner Up Sync API"""
from datetime import datetime
from typing import List, Optional
from uuid import UUID
from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, and_
from pydantic import BaseModel
from app.core.database import get_db
from app.core.security import get_current_user
from app.models.models import Workout, User, WorkoutStatus, SocialVisibility, ActivityType

router = APIRouter()

class SyncItem(BaseModel):
    entity_type: str; entity_id: str; operation: str
    payload: Optional[dict]=None; client_updated_at: datetime

class SyncPushRequest(BaseModel):
    device_id: str; items: List[SyncItem]; last_sync_at: Optional[datetime]=None

@router.post("/push")
async def sync_push(payload: SyncPushRequest, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    processed,errors,conflicts=0,[],[]
    for item in payload.items:
        try:
            if item.entity_type=="workout": await _sync_workout(item,current_user,db,conflicts)
            elif item.entity_type=="profile": await _sync_profile(item,current_user,db)
            processed+=1
        except Exception as e: errors.append({"entity_id":item.entity_id,"error":str(e)})
    await db.commit()
    return {"processed":processed,"errors":errors,"server_time":datetime.utcnow().isoformat(),"conflict_ids":conflicts}

async def _sync_workout(item,user,db,conflicts):
    data=item.payload or {}
    if item.operation=="create":
        if (await db.execute(select(Workout).where(Workout.user_id==user.id,Workout.local_id==item.entity_id))).scalar_one_or_none(): return
        try: act=ActivityType(data.get("activity_type","running"))
        except ValueError: act=ActivityType.RUNNING
        w=Workout(user_id=user.id,local_id=item.entity_id,status=WorkoutStatus.COMPLETED,activity_type=act,started_at=datetime.fromisoformat(data.get("started_at",datetime.utcnow().isoformat())),ended_at=datetime.fromisoformat(data["ended_at"]) if data.get("ended_at") else None,distance_km=data.get("distance_km",0),duration_seconds=data.get("duration_seconds",0),calories=data.get("calories",0),elevation_gain_m=data.get("elevation_gain_m",0),avg_pace_min_per_km=data.get("avg_pace_min_per_km"),avg_heart_rate=data.get("avg_heart_rate"),steps=data.get("steps"),gps_track=data.get("gps_track"),laps=data.get("laps"),title=data.get("title"),synced_at=datetime.utcnow())
        if w.duration_seconds>0 and w.distance_km>0:
            w.avg_speed_kmh=round(w.distance_km/(w.duration_seconds/3600),2)
            if not w.avg_pace_min_per_km: w.avg_pace_min_per_km=round((w.duration_seconds/60)/w.distance_km,2)
        if data.get("gps_track") and len(data["gps_track"])>0: w.start_lat=data["gps_track"][0].get("lat"); w.start_lng=data["gps_track"][0].get("lng")
        db.add(w)
    elif item.operation=="update":
        w=(await db.execute(select(Workout).where(Workout.user_id==user.id,Workout.local_id==item.entity_id))).scalar_one_or_none()
        if not w: return
        if w.updated_at and item.client_updated_at and w.updated_at>item.client_updated_at: conflicts.append(item.entity_id); return
        for f in ["title","notes","visibility"]:
            if f in data: setattr(w,f,data[f])
    elif item.operation=="delete":
        w=(await db.execute(select(Workout).where(Workout.user_id==user.id,Workout.local_id==item.entity_id))).scalar_one_or_none()
        if w: await db.delete(w)

async def _sync_profile(item,user,db):
    data=item.payload or {}
    for f in ["display_name","bio","weight_kg","height_cm","age","units_metric","voice_coaching_enabled","auto_pause_enabled"]:
        if f in data: setattr(user,f,data[f])

@router.get("/pull")
async def sync_pull(since: Optional[datetime]=None, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    filters=[Workout.user_id==current_user.id,Workout.status==WorkoutStatus.COMPLETED]
    if since: filters.append(Workout.updated_at>=since)
    ws=(await db.execute(select(Workout).where(and_(*filters)).order_by(Workout.updated_at.desc()).limit(200))).scalars().all()
    return {"server_time":datetime.utcnow().isoformat(),"workouts":[{"id":str(w.id),"local_id":w.local_id,"activity_type":w.activity_type,"started_at":w.started_at.isoformat(),"ended_at":w.ended_at.isoformat() if w.ended_at else None,"distance_km":w.distance_km,"duration_seconds":w.duration_seconds,"calories":w.calories,"elevation_gain_m":w.elevation_gain_m,"avg_pace_min_per_km":w.avg_pace_min_per_km,"avg_heart_rate":w.avg_heart_rate,"steps":w.steps,"title":w.title,"visibility":w.visibility,"likes_count":w.likes_count,"ai_summary":w.ai_summary,"has_gps":bool(w.gps_track),"start_lat":w.start_lat,"start_lng":w.start_lng,"updated_at":w.updated_at.isoformat() if w.updated_at else None} for w in ws],"profile":{"id":str(current_user.id),"display_name":current_user.display_name,"subscription_tier":current_user.subscription_tier,"total_workouts":current_user.total_workouts,"total_distance_km":current_user.total_distance_km,"vo2max_estimate":current_user.vo2max_estimate}}

@router.get("/status")
async def sync_status(current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    unsynced=(await db.execute(select(Workout).where(Workout.user_id==current_user.id,Workout.synced_at.is_(None)))).scalars().all()
    return {"unsynced_count":len(unsynced),"last_sync":current_user.last_active_at,"server_time":datetime.utcnow().isoformat()}
