"""Runner Up Users API"""
import json
from datetime import datetime
from uuid import UUID
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, and_
from pydantic import BaseModel, EmailStr
from app.core.database import get_db
from app.core.security import get_current_user
from app.models.models import User, Workout, UserAchievement, Achievement, WorkoutStatus, SubscriptionTier

router = APIRouter()

class ProfileUpdate(BaseModel):
    display_name: Optional[str]=None; bio: Optional[str]=None; username: Optional[str]=None
    age: Optional[int]=None; weight_kg: Optional[float]=None; height_cm: Optional[float]=None
    gender: Optional[str]=None; units_metric: Optional[bool]=None
    voice_coaching_enabled: Optional[bool]=None; auto_pause_enabled: Optional[bool]=None
    visibility: Optional[str]=None; ad_consent: Optional[bool]=None; analytics_consent: Optional[bool]=None

@router.get("/me")
async def get_me(current_user: User = Depends(get_current_user)):
    return {"id":str(current_user.id),"email":current_user.email,"username":current_user.username,"display_name":current_user.display_name,"bio":current_user.bio,"avatar_url":current_user.avatar_url,"age":current_user.age,"weight_kg":current_user.weight_kg,"height_cm":current_user.height_cm,"gender":current_user.gender,"units_metric":current_user.units_metric,"voice_coaching_enabled":current_user.voice_coaching_enabled,"auto_pause_enabled":current_user.auto_pause_enabled,"visibility":current_user.visibility,"subscription_tier":current_user.subscription_tier,"ad_consent":current_user.ad_consent,"analytics_consent":current_user.analytics_consent,"gdpr_consent":current_user.gdpr_consent,"total_workouts":current_user.total_workouts,"total_distance_km":current_user.total_distance_km,"total_calories":current_user.total_calories,"vo2max_estimate":current_user.vo2max_estimate,"created_at":current_user.created_at.isoformat() if current_user.created_at else None}

@router.put("/me")
async def update_me(payload: ProfileUpdate, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    if payload.username and payload.username != current_user.username:
        if (await db.execute(select(User).where(User.username==payload.username))).scalar_one_or_none():
            raise HTTPException(409,"Username taken")
    for f, v in payload.model_dump(exclude_none=True).items(): setattr(current_user, f, v)
    await db.commit()
    return {"message":"Updated","updated_fields":list(payload.model_dump(exclude_none=True).keys())}

@router.post("/me/avatar-upload-url")
async def get_avatar_url(current_user: User = Depends(get_current_user)):
    from app.services.storage import storage
    return await storage.generate_upload_url(user_id=str(current_user.id), file_type="avatar", content_type="image/jpeg", file_extension="jpg")

@router.post("/me/avatar")
async def confirm_avatar(key: str, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    from app.core.config import settings
    current_user.avatar_url = f"{settings.CDN_BASE_URL}/{key}"; await db.commit()
    return {"avatar_url": current_user.avatar_url}

@router.get("/me/export")
async def export_data(current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    from app.services.storage import storage
    from app.services.email import email_service
    workouts = (await db.execute(select(Workout).where(Workout.user_id==current_user.id))).scalars().all()
    data = {"export_date":datetime.utcnow().isoformat(),"user":{"id":str(current_user.id),"email":current_user.email,"display_name":current_user.display_name},"workouts":[{"id":str(w.id),"activity_type":w.activity_type,"started_at":w.started_at.isoformat(),"distance_km":w.distance_km,"duration_seconds":w.duration_seconds,"gps_track":w.gps_track} for w in workouts]}
    result = await storage.upload_gdpr_export(json_data=json.dumps(data,default=str), user_id=str(current_user.id))
    email_service.send_gdpr_export(to_email=current_user.email, display_name=current_user.display_name or "there", download_url=result["download_url"])
    return {"message":"Export ready. Check your email.","download_url":result["download_url"],"expires_in_hours":24,"workout_count":len(workouts)}

@router.delete("/me")
async def delete_account(current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    from app.tasks.gdpr_tasks import schedule_account_deletion
    current_user.email=f"deleted_{current_user.id}@deleted.runnerup"; current_user.username=None; current_user.display_name="Deleted User"; current_user.bio=None; current_user.avatar_url=None; current_user.google_id=None; current_user.apple_id=None; current_user.stripe_customer_id=None; current_user.hashed_password=None; current_user.is_active=False; current_user.data_deleted=True
    await db.commit()
    schedule_account_deletion.delay(str(current_user.id))
    return {"message":"Account deletion scheduled. All data will be erased within 30 days."}

@router.get("/me/stats")
async def get_stats(current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    q = select(Workout.activity_type, func.count(Workout.id).label("c"), func.coalesce(func.sum(Workout.distance_km),0).label("d"), func.coalesce(func.sum(Workout.duration_seconds),0).label("du")).where(and_(Workout.user_id==current_user.id, Workout.status==WorkoutStatus.COMPLETED)).group_by(Workout.activity_type)
    rows = (await db.execute(q)).all()
    return {"totals":{"workouts":current_user.total_workouts,"distance_km":round(current_user.total_distance_km,1),"calories":current_user.total_calories,"vo2max":current_user.vo2max_estimate},"by_activity":[{"activity_type":r.activity_type,"workouts":r.c,"distance_km":round(float(r.d),1),"duration_hours":round(float(r.du)/3600,1)} for r in rows]}
