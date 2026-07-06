"""Runner Up Analytics API"""
from datetime import datetime, timedelta
from typing import Optional
from enum import Enum
from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, and_, desc
from app.core.database import get_db
from app.core.security import get_current_user
from app.models.models import Workout, User, ActivityType, WorkoutStatus, SubscriptionTier

router = APIRouter()

class TrendPeriod(str, Enum):
    WEEK="week"; MONTH="month"; YEAR="year"

@router.get("/summary")
async def get_summary(current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    now=datetime.utcnow(); ws=now-timedelta(days=now.weekday()); ms=now.replace(day=1)
    base=and_(Workout.user_id==current_user.id,Workout.status==WorkoutStatus.COMPLETED)
    async def agg(extra=None):
        f=base if extra is None else and_(base,extra)
        r=(await db.execute(select(func.count(Workout.id).label("c"),func.coalesce(func.sum(Workout.distance_km),0).label("d"),func.coalesce(func.sum(Workout.duration_seconds),0).label("du"),func.coalesce(func.sum(Workout.calories),0).label("ca")).where(f))).one()
        return {"workouts":r.c,"distance_km":round(float(r.d),2),"duration_seconds":int(r.du),"calories":int(r.ca)}
    # streak
    dates=[r[0] for r in (await db.execute(select(func.date(Workout.started_at)).where(base).distinct().order_by(desc(func.date(Workout.started_at))).limit(90))).all()]
    streak,expected=0,datetime.utcnow().date()
    for d in dates:
        if d==expected: streak+=1; expected=d-timedelta(days=1)
        else: break
    return {"all_time":await agg(),"this_week":await agg(Workout.started_at>=ws),"this_month":await agg(Workout.started_at>=ms),"streak_days":streak,"vo2max":current_user.vo2max_estimate,"subscription_tier":current_user.subscription_tier}

@router.get("/trends")
async def get_trends(period: TrendPeriod=TrendPeriod.MONTH, activity_type: Optional[ActivityType]=None, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    now=datetime.utcnow()
    if period==TrendPeriod.WEEK: start,ge,lb=now-timedelta(weeks=12),func.date_trunc("week",Workout.started_at),"week"
    elif period==TrendPeriod.MONTH: start,ge,lb=now-timedelta(days=365),func.date_trunc("month",Workout.started_at),"month"
    else: start,ge,lb=now-timedelta(days=365*3),func.date_trunc("year",Workout.started_at),"year"
    filters=and_(Workout.user_id==current_user.id,Workout.status==WorkoutStatus.COMPLETED,Workout.started_at>=start)
    if activity_type: filters=and_(filters,Workout.activity_type==activity_type)
    q=select(ge.label("p"),func.count(Workout.id).label("c"),func.coalesce(func.sum(Workout.distance_km),0).label("d"),func.coalesce(func.sum(Workout.duration_seconds),0).label("du"),func.coalesce(func.sum(Workout.calories),0).label("ca"),func.coalesce(func.avg(Workout.avg_pace_min_per_km),0).label("ap")).where(filters).group_by(ge).order_by(ge)
    rows=(await db.execute(q)).all()
    return {"period_type":lb,"data":[{"period":str(r.p)[:10] if r.p else None,"workouts":r.c,"distance_km":round(float(r.d),2),"duration_seconds":int(r.du),"calories":int(r.ca),"avg_pace_min_per_km":round(float(r.ap),2) if r.ap else None} for r in rows]}

@router.get("/heart-rate-zones")
async def get_hr_zones(current_user: User=Depends(get_current_user)):
    mhr=220-(current_user.age or 30)
    zones=[{"name":n,"min_pct":mn,"max_pct":mx,"color":c,"min_bpm":int(mhr*mn/100),"max_bpm":int(mhr*mx/100)} for n,mn,mx,c in [("Zone 1 — Recovery",50,60,"#6B7280"),("Zone 2 — Aerobic",60,70,"#3B82F6"),("Zone 3 — Tempo",70,80,"#10B981"),("Zone 4 — Threshold",80,90,"#F59E0B"),("Zone 5 — Max Effort",90,100,"#EF4444")]]
    return {"max_hr_estimate":mhr,"zones":zones}

@router.get("/vo2max")
async def get_vo2max(current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    runs=(await db.execute(select(Workout).where(Workout.user_id==current_user.id,Workout.status==WorkoutStatus.COMPLETED,Workout.activity_type==ActivityType.RUNNING,Workout.distance_km>=1.5).order_by(desc(Workout.started_at)).limit(5))).scalars().all()
    if not runs: return {"vo2max":current_user.vo2max_estimate,"confidence":"low"}
    best=min(runs,key=lambda w:w.avg_pace_min_per_km or 999)
    if not best.avg_pace_min_per_km or not best.duration_seconds: return {"vo2max":current_user.vo2max_estimate,"confidence":"low"}
    sm=(best.distance_km*1000)/(best.duration_seconds/60)
    v=round(max(20,min(90,-4.60+0.182258*sm+0.000104*sm**2)),1)
    return {"vo2max":v,"confidence":"medium","fitness_category":"Above Average" if v>46 else "Average"}

@router.get("/training-load")
async def get_training_load(current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    since=datetime.utcnow()-timedelta(days=42)
    q=select(func.date(Workout.started_at).label("d"),func.coalesce(func.sum(Workout.training_load),0).label("l")).where(Workout.user_id==current_user.id,Workout.status==WorkoutStatus.COMPLETED,Workout.started_at>=since).group_by(func.date(Workout.started_at))
    daily={str(r.d):float(r.l) for r in (await db.execute(q)).all()}
    now=datetime.utcnow()
    atl=sum(daily.get(str((now-timedelta(days=i)).date()),0) for i in range(7))/7
    ctl=sum(daily.get(str((now-timedelta(days=i)).date()),0) for i in range(42))/42
    tsb=ctl-atl
    return {"acute_training_load":round(atl,1),"chronic_training_load":round(ctl,1),"training_stress_balance":round(tsb,1),"form":"peak" if tsb>10 else "tired" if tsb<-20 else "optimal","daily_loads":[{"date":str((now-timedelta(days=i)).date()),"load":daily.get(str((now-timedelta(days=i)).date()),0)} for i in range(42,-1,-1)]}

@router.get("/heatmap")
async def get_heatmap(activity_type: Optional[ActivityType]=None, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    if current_user.subscription_tier==SubscriptionTier.FREE: return {"error":"premium_required"}
    filters=[Workout.user_id==current_user.id,Workout.status==WorkoutStatus.COMPLETED]
    if activity_type: filters.append(Workout.activity_type==activity_type)
    result=await db.execute(select(Workout.gps_track).where(*filters).limit(50))
    points=[{"lat":pt["lat"],"lng":pt["lng"]} for (track,) in result.all() if track for pt in track[::10] if pt.get("lat") and pt.get("lng")]
    return {"points":points,"count":len(points)}
