"""Runner Up AI Coaching API"""
from datetime import datetime, timedelta
from typing import Optional, List
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, desc
from pydantic import BaseModel
import openai, json
from app.core.config import settings
from app.core.database import get_db
from app.core.security import get_current_user
from app.models.models import User, Workout, TrainingPlan, SubscriptionTier, WorkoutStatus, ActivityType

router = APIRouter()
client = openai.AsyncOpenAI(api_key=settings.OPENAI_API_KEY)

def _require_premium(user):
    if user.subscription_tier == SubscriptionTier.FREE:
        raise HTTPException(403, {"error":"premium_required","message":"AI coaching requires Pro subscription"})

async def _history(user_id, db):
    q=select(Workout).where(Workout.user_id==user_id,Workout.status==WorkoutStatus.COMPLETED).order_by(desc(Workout.started_at)).limit(10)
    ws=(await db.execute(q)).scalars().all()
    if not ws: return "No recent workouts."
    return "
".join([f"- {w.activity_type} on {w.started_at.date()}: {w.distance_km:.1f}km in {w.duration_seconds//60}min"+(f", {round(w.avg_pace_min_per_km,1)} min/km" if w.avg_pace_min_per_km else "") for w in ws])

class RecoRequest(BaseModel):
    goal: Optional[str]=None; available_days: int=4; preferred_activities: Optional[List[str]]=None

class PlanRequest(BaseModel):
    goal: str; weeks: int=8; activity_type: ActivityType=ActivityType.RUNNING; current_fitness_level: str="beginner"

class PacingRequest(BaseModel):
    target_distance_km: float; goal_time_seconds: Optional[int]=None

@router.post("/recommendations")
async def get_recommendations(payload: RecoRequest, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    _require_premium(current_user)
    history=await _history(current_user.id,db)
    prompt=f"User age {current_user.age or "unknown"}, goal: {payload.goal or "general fitness"}, available days: {payload.available_days}.\nRecent:\n{history}\nReturn ONLY valid JSON: {{"recommendations":[{{"title":str,"activity_type":str,"description":str,"duration_minutes":int,"intensity":str,"estimated_calories":int,"tips":[str]}}],"weekly_overview":str,"recovery_advice":str}}"
    try:
        resp=await client.chat.completions.create(model="gpt-4o-mini",messages=[{"role":"system","content":"Runner Up AI Coach. Return only valid JSON."},{"role":"user","content":prompt}],temperature=0.7,max_tokens=1000)
        return json.loads(resp.choices[0].message.content)
    except Exception:
        return {"recommendations":[{"title":"Easy Recovery Run","activity_type":"running","description":"30-40 minutes at conversational pace.","duration_minutes":35,"intensity":"easy","estimated_calories":280,"tips":["Stay hydrated","Focus on form"]}],"weekly_overview":"Great week ahead!","recovery_advice":"Prioritize sleep and protein."}

@router.post("/training-plan")
async def generate_plan(payload: PlanRequest, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    _require_premium(current_user)
    prompt=f"Create a {payload.weeks}-week {payload.activity_type} plan for {payload.current_fitness_level} with goal: "{payload.goal}". Return ONLY valid JSON: {{"title":str,"description":str,"goal":str,"weeks":{payload.weeks},"schedule":[{{"week":int,"theme":str,"days":[{{"day":str,"workout":{{"title":str,"duration_minutes":int,"distance_km":float,"intensity":str,"description":str}}}}]}}],"tips":[str],"expected_outcome":str}}"
    try:
        resp=await client.chat.completions.create(model="gpt-4o-mini",messages=[{"role":"system","content":"Expert coach. Return only valid JSON."},{"role":"user","content":prompt}],temperature=0.5,max_tokens=2000)
        plan_data=json.loads(resp.choices[0].message.content)
    except Exception:
        plan_data={"title":payload.goal,"description":"AI-generated plan","goal":payload.goal,"weeks":payload.weeks,"schedule":[],"tips":["Stay consistent"],"expected_outcome":f"Achieve: {payload.goal}"}
    plan=TrainingPlan(user_id=current_user.id,title=plan_data.get("title",payload.goal),goal=payload.goal,weeks=payload.weeks,plan_data=plan_data,is_active=True,ai_generated=True)
    db.add(plan); await db.commit(); await db.refresh(plan)
    plan_data["plan_id"]=str(plan.id); return plan_data

@router.post("/pacing-advice")
async def get_pacing(payload: PacingRequest, current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    _require_premium(current_user)
    history=await _history(current_user.id,db)
    goal_str=""
    if payload.goal_time_seconds: m,s=payload.goal_time_seconds//60,payload.goal_time_seconds%60; goal_str=f" with goal {m}:{s:02d}"
    prompt=f"Runner wants to run {payload.target_distance_km}km{goal_str}.\nRecent:\n{history}\nReturn ONLY valid JSON: {{"recommended_pace_min_per_km":float,"strategy":str,"strategy_description":str,"key_tips":[str],"estimated_finish_time":str,"warnings":[str]}}"
    try:
        resp=await client.chat.completions.create(model="gpt-4o-mini",messages=[{"role":"system","content":"Expert coach. Return only valid JSON."},{"role":"user","content":prompt}],temperature=0.3,max_tokens=600)
        return json.loads(resp.choices[0].message.content)
    except Exception:
        return {"recommended_pace_min_per_km":5.5,"strategy":"even split","strategy_description":"Maintain steady effort.","key_tips":["Start conservatively"],"estimated_finish_time":"N/A","warnings":[]}

@router.get("/fatigue")
async def get_fatigue(current_user: User=Depends(get_current_user), db: AsyncSession=Depends(get_db)):
    _require_premium(current_user)
    since=datetime.utcnow()-timedelta(days=7)
    recent=(await db.execute(select(Workout).where(Workout.user_id==current_user.id,Workout.status==WorkoutStatus.COMPLETED,Workout.started_at>=since))).scalars().all()
    tl=sum(w.training_load or 0 for w in recent); td=sum(w.duration_seconds for w in recent)
    if tl>500 or td>18000: lvl,rec,ready="high","Rest day needed.",False
    elif tl>300 or td>10800: lvl,rec,ready="moderate","Easy workout or cross-training.",True
    else: lvl,rec,ready="low","Ready to train hard!",True
    return {"fatigue_level":lvl,"ready_to_train":ready,"recommendation":rec,"weekly_load":tl,"weekly_duration_hours":round(td/3600,1),"workouts_this_week":len(recent)}

async def generate_workout_summary(workout) -> str:
    try:
        resp=await client.chat.completions.create(model="gpt-4o-mini",messages=[{"role":"user","content":f"Write a motivating 2-sentence summary for: {workout.activity_type} {workout.distance_km:.2f}km in {workout.duration_seconds//60}min, {workout.calories} kcal. No markdown."}],temperature=0.8,max_tokens=100)
        return resp.choices[0].message.content.strip()
    except Exception:
        return f"Great {workout.activity_type}! You covered {workout.distance_km:.1f}km in {workout.duration_seconds//60} minutes."
