"""Runner Up Admin API"""
import os
from datetime import datetime, timedelta
from fastapi import APIRouter, Depends, HTTPException, Header
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, text
from app.core.database import get_db
from app.models.models import User, Workout, Subscription, SubscriptionStatus, SubscriptionTier

router = APIRouter()
ADMIN_KEY = os.environ.get("ADMIN_API_KEY","")

def verify_admin(x_admin_key: str=Header(...)):
    if not ADMIN_KEY or x_admin_key!=ADMIN_KEY: raise HTTPException(403,"Invalid admin key")

@router.get("/analytics", dependencies=[Depends(verify_admin)])
async def platform_analytics(db: AsyncSession=Depends(get_db)):
    now=datetime.utcnow(); d=now-timedelta(days=1); w=now-timedelta(days=7); m=now-timedelta(days=30)
    tu=(await db.execute(select(func.count(User.id)))).scalar()
    dau=(await db.execute(select(func.count(User.id)).where(User.last_active_at>=d))).scalar()
    mau=(await db.execute(select(func.count(User.id)).where(User.last_active_at>=m))).scalar()
    new_today=(await db.execute(select(func.count(User.id)).where(User.created_at>=d))).scalar()
    subs={t.value:(await db.execute(select(func.count(User.id)).where(User.subscription_tier==t))).scalar() for t in SubscriptionTier}
    active_subs=(await db.execute(select(func.count(Subscription.id)).where(Subscription.status==SubscriptionStatus.ACTIVE))).scalar()
    mrr=(subs.get("pro_monthly",0)*9.99)+(subs.get("pro_yearly",0)*79.99/12)
    wt=(await db.execute(select(func.count(Workout.id)).where(Workout.created_at>=d))).scalar()
    return {"timestamp":now.isoformat(),"users":{"total":tu,"dau":dau,"mau":mau,"new_today":new_today,"dau_mau_pct":round(dau/mau*100,1) if mau else 0},"subscriptions":{"by_tier":subs,"active_paid":active_subs,"conversion_pct":round(active_subs/tu*100,2) if tu else 0},"revenue":{"mrr_usd":round(mrr,2),"arr_usd":round(mrr*12,2),"arpu_usd":round(mrr/mau,4) if mau else 0},"workouts":{"today":wt}}

@router.get("/users/recent", dependencies=[Depends(verify_admin)])
async def recent_users(limit: int=20, db: AsyncSession=Depends(get_db)):
    users=(await db.execute(select(User).order_by(User.created_at.desc()).limit(limit))).scalars().all()
    return [{"id":str(u.id),"email":u.email,"display_name":u.display_name,"subscription_tier":u.subscription_tier,"total_workouts":u.total_workouts,"created_at":u.created_at.isoformat() if u.created_at else None} for u in users]

@router.get("/db/stats", dependencies=[Depends(verify_admin)])
async def db_stats(db: AsyncSession=Depends(get_db)):
    result=await db.execute(text("SELECT relname,n_live_tup,pg_size_pretty(pg_total_relation_size(relid)) FROM pg_stat_user_tables ORDER BY n_live_tup DESC LIMIT 20"))
    return {"tables":[{"table":r[0],"rows":r[1],"size":r[2]} for r in result.fetchall()]}
