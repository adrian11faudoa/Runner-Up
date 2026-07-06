"""Runner Up Challenges API"""
from datetime import datetime
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, desc, func, and_
from app.core.database import get_db
from app.core.security import get_current_user
from app.models.models import User, Challenge, ChallengeParticipant, Achievement, UserAchievement, Workout, WorkoutStatus

router = APIRouter()

@router.get("")
async def list_challenges(current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    now=datetime.utcnow()
    chs=(await db.execute(select(Challenge).where(Challenge.is_active==True,Challenge.ends_at>now).order_by(Challenge.ends_at))).scalars().all()
    up={str(p.challenge_id):p for p in (await db.execute(select(ChallengeParticipant).where(ChallengeParticipant.user_id==current_user.id))).scalars().all()}
    return [{"id":str(c.id),"title":c.title,"description":c.description,"activity_type":c.activity_type,"goal_type":c.goal_type,"goal_value":c.goal_value,"starts_at":c.starts_at.isoformat(),"ends_at":c.ends_at.isoformat(),"badge_icon":c.badge_icon,"badge_color":c.badge_color,"days_left":max(0,(c.ends_at-now).days),"joined":str(c.id) in up,"progress":up[str(c.id)].progress if str(c.id) in up else 0,"completed":up[str(c.id)].completed if str(c.id) in up else False} for c in chs]

@router.post("/{challenge_id}/join")
async def join_challenge(challenge_id: UUID, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    ch=(await db.execute(select(Challenge).where(Challenge.id==challenge_id))).scalar_one_or_none()
    if not ch or not ch.is_active: raise HTTPException(404,"Not found")
    if ch.ends_at<datetime.utcnow(): raise HTTPException(400,"Ended")
    if (await db.execute(select(ChallengeParticipant).where(ChallengeParticipant.challenge_id==challenge_id,ChallengeParticipant.user_id==current_user.id))).scalar_one_or_none():
        raise HTTPException(409,"Already joined")
    db.add(ChallengeParticipant(challenge_id=challenge_id,user_id=current_user.id,progress=0)); await db.commit(); return {"joined":True}

@router.delete("/{challenge_id}/leave", status_code=204)
async def leave_challenge(challenge_id: UUID, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    p=(await db.execute(select(ChallengeParticipant).where(ChallengeParticipant.challenge_id==challenge_id,ChallengeParticipant.user_id==current_user.id))).scalar_one_or_none()
    if not p: raise HTTPException(404,"Not participating")
    await db.delete(p); await db.commit()

@router.get("/{challenge_id}/leaderboard")
async def get_leaderboard(challenge_id: UUID, limit: int=Query(50,le=100), current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    ch=(await db.execute(select(Challenge).where(Challenge.id==challenge_id))).scalar_one_or_none()
    if not ch: raise HTTPException(404,"Not found")
    rows=(await db.execute(select(ChallengeParticipant,User).join(User,ChallengeParticipant.user_id==User.id).where(ChallengeParticipant.challenge_id==challenge_id).order_by(desc(ChallengeParticipant.progress)).limit(limit))).all()
    entries=[{"rank":i+1,"user":{"id":str(u.id),"display_name":u.display_name,"avatar_url":u.avatar_url},"progress":p.progress,"progress_pct":min(100,round(p.progress/ch.goal_value*100,1)),"completed":p.completed,"is_current_user":u.id==current_user.id} for i,(p,u) in enumerate(rows)]
    return {"challenge":{"id":str(ch.id),"title":ch.title,"goal_type":ch.goal_type,"goal_value":ch.goal_value,"ends_at":ch.ends_at.isoformat()},"leaderboard":entries,"total_participants":len(entries)}

@router.get("/achievements/all")
async def get_achievements(current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    all_ach=(await db.execute(select(Achievement))).scalars().all()
    earned={str(ua.achievement_id):ua for ua in (await db.execute(select(UserAchievement).where(UserAchievement.user_id==current_user.id))).scalars().all()}
    return [{"id":str(a.id),"key":a.key,"title":a.title,"description":a.description,"icon":a.icon,"category":a.category,"earned":str(a.id) in earned,"earned_at":earned[str(a.id)].earned_at.isoformat() if str(a.id) in earned else None} for a in all_ach]
