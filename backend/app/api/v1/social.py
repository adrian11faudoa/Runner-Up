"""Runner Up Social API"""
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, and_, desc, func
from pydantic import BaseModel
from app.core.database import get_db
from app.core.security import get_current_user
from app.models.models import User, Workout, UserFollow, WorkoutComment, WorkoutStatus, SocialVisibility

router = APIRouter()

class CommentCreate(BaseModel):
    content: str

@router.get("/feed")
async def get_feed(limit: int=Query(20,le=50), offset: int=0, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    ids=[r[0] for r in (await db.execute(select(UserFollow.followed_id).where(UserFollow.follower_id==current_user.id))).all()]+[current_user.id]
    rows=(await db.execute(select(Workout,User).join(User,Workout.user_id==User.id).where(Workout.user_id.in_(ids),Workout.status==WorkoutStatus.COMPLETED,Workout.visibility.in_([SocialVisibility.PUBLIC,SocialVisibility.FOLLOWERS])).order_by(desc(Workout.started_at)).limit(limit).offset(offset))).all()
    return [{"workout":{"id":str(w.id),"activity_type":w.activity_type,"title":w.title,"distance_km":w.distance_km,"duration_seconds":w.duration_seconds,"avg_pace_min_per_km":w.avg_pace_min_per_km,"calories":w.calories,"started_at":w.started_at.isoformat(),"likes_count":w.likes_count,"comments_count":w.comments_count,"ai_summary":w.ai_summary,"start_lat":w.start_lat,"start_lng":w.start_lng},"user":{"id":str(u.id),"display_name":u.display_name,"avatar_url":u.avatar_url},"is_own":w.user_id==current_user.id} for w,u in rows]

@router.get("/users/{user_id}/profile")
async def get_profile(user_id: UUID, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    user=(await db.execute(select(User).where(User.id==user_id))).scalar_one_or_none()
    if not user or not user.is_active or user.data_deleted: raise HTTPException(404,"Not found")
    is_following=bool((await db.execute(select(UserFollow).where(UserFollow.follower_id==current_user.id,UserFollow.followed_id==user_id))).scalar_one_or_none())
    fc=(await db.execute(select(func.count()).where(UserFollow.followed_id==user_id))).scalar()
    fg=(await db.execute(select(func.count()).where(UserFollow.follower_id==user_id))).scalar()
    ws=(await db.execute(select(Workout).where(Workout.user_id==user_id,Workout.status==WorkoutStatus.COMPLETED,Workout.visibility==SocialVisibility.PUBLIC).order_by(desc(Workout.started_at)).limit(6))).scalars().all()
    return {"id":str(user.id),"display_name":user.display_name,"username":user.username,"bio":user.bio,"avatar_url":user.avatar_url,"is_following":is_following,"followers_count":fc,"following_count":fg,"stats":{"total_workouts":user.total_workouts,"total_distance_km":round(user.total_distance_km,1),"vo2max":user.vo2max_estimate},"recent_workouts":[{"id":str(w.id),"activity_type":w.activity_type,"distance_km":w.distance_km,"duration_seconds":w.duration_seconds,"started_at":w.started_at.isoformat()} for w in ws]}

@router.post("/users/{user_id}/follow")
async def toggle_follow(user_id: UUID, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    if user_id==current_user.id: raise HTTPException(400,"Cannot follow yourself")
    if not (await db.execute(select(User).where(User.id==user_id))).scalar_one_or_none(): raise HTTPException(404,"Not found")
    existing=(await db.execute(select(UserFollow).where(UserFollow.follower_id==current_user.id,UserFollow.followed_id==user_id))).scalar_one_or_none()
    if existing: await db.delete(existing); await db.commit(); return {"following":False}
    db.add(UserFollow(follower_id=current_user.id,followed_id=user_id)); await db.commit(); return {"following":True}

@router.get("/workouts/{workout_id}/comments")
async def get_comments(workout_id: UUID, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    rows=(await db.execute(select(WorkoutComment,User).join(User,WorkoutComment.user_id==User.id).where(WorkoutComment.workout_id==workout_id).order_by(WorkoutComment.created_at))).all()
    return [{"id":str(c.id),"content":c.content,"created_at":c.created_at.isoformat(),"user":{"id":str(u.id),"display_name":u.display_name,"avatar_url":u.avatar_url},"is_own":c.user_id==current_user.id} for c,u in rows]

@router.post("/workouts/{workout_id}/comments", status_code=201)
async def add_comment(workout_id: UUID, payload: CommentCreate, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    if not payload.content.strip(): raise HTTPException(400,"Empty comment")
    if len(payload.content)>500: raise HTTPException(400,"Too long")
    w=(await db.execute(select(Workout).where(Workout.id==workout_id))).scalar_one_or_none()
    if not w: raise HTTPException(404,"Not found")
    c=WorkoutComment(workout_id=workout_id,user_id=current_user.id,content=payload.content.strip()); db.add(c); w.comments_count+=1; await db.commit(); await db.refresh(c)
    return {"id":str(c.id),"content":c.content,"created_at":c.created_at.isoformat(),"user":{"id":str(current_user.id),"display_name":current_user.display_name}}

@router.delete("/workouts/{workout_id}/comments/{comment_id}", status_code=204)
async def delete_comment(workout_id: UUID, comment_id: UUID, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    c=(await db.execute(select(WorkoutComment).where(WorkoutComment.id==comment_id,WorkoutComment.workout_id==workout_id))).scalar_one_or_none()
    if not c: raise HTTPException(404,"Not found")
    if c.user_id!=current_user.id: raise HTTPException(403,"Not yours")
    w=(await db.execute(select(Workout).where(Workout.id==workout_id))).scalar_one_or_none()
    if w: w.comments_count=max(0,w.comments_count-1)
    await db.delete(c); await db.commit()

@router.get("/search")
async def search_users(q: str=Query(...,min_length=2), current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    result=await db.execute(select(User).where(and_(User.is_active==True,User.data_deleted==False,(User.display_name.ilike(f"%{q}%"))|(User.username.ilike(f"%{q}%")))).limit(20))
    return [{"id":str(u.id),"display_name":u.display_name,"username":u.username,"avatar_url":u.avatar_url,"total_workouts":u.total_workouts} for u in result.scalars().all() if u.id!=current_user.id]
