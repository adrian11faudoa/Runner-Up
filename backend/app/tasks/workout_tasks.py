"""Runner Up Celery Tasks"""
import asyncio, logging, math
from datetime import datetime
from app.tasks.celery_app import celery_app

logger = logging.getLogger(__name__)

@celery_app.task(bind=True, max_retries=3, default_retry_delay=60)
def process_workout_completion(self, workout_id: str, user_id: str):
    try:
        loop = asyncio.new_event_loop()
        asyncio.set_event_loop(loop)
        loop.run_until_complete(_process(workout_id, user_id))
    except Exception as exc:
        raise self.retry(exc=exc)

async def _process(workout_id, user_id):
    from app.core.database import AsyncSessionLocal
    from app.models.models import Workout, User, Achievement, UserAchievement, Challenge, ActivityType, WorkoutStatus
    from sqlalchemy import select, and_, func
    async with AsyncSessionLocal() as db:
        w = (await db.execute(select(Workout).where(Workout.id==workout_id))).scalar_one_or_none()
        u = (await db.execute(select(User).where(User.id==user_id))).scalar_one_or_none()
        if not w or not u: return
        # AI summary
        try:
            from app.api.v1.ai_coaching import generate_workout_summary
            w.ai_summary = await generate_workout_summary(w)
        except Exception:
            w.ai_summary = f"Great {w.activity_type} workout covering {w.distance_km:.1f}km!"
        # Training load
        if w.duration_seconds > 0:
            hr_i = 1.0
            if w.avg_heart_rate and u.age:
                hr_r = w.avg_heart_rate / (220 - u.age)
                hr_i = 0.64 * math.exp(1.92 * hr_r)
            w.training_load = round((w.duration_seconds/60)*hr_i, 1)
            w.recovery_time_hours = max(12, int(w.training_load*0.3))
        # Update stats
        stats = (await db.execute(select(func.count(Workout.id).label("c"), func.coalesce(func.sum(Workout.distance_km),0).label("d"), func.coalesce(func.sum(Workout.duration_seconds),0).label("du"), func.coalesce(func.sum(Workout.calories),0).label("ca")).where(Workout.user_id==u.id, Workout.status==WorkoutStatus.COMPLETED))).one()
        u.total_workouts=stats.c; u.total_distance_km=float(stats.d); u.total_duration_seconds=int(stats.du); u.total_calories=int(stats.ca)
        # VO2max
        if w.activity_type==ActivityType.RUNNING and w.avg_pace_min_per_km and w.duration_seconds>0:
            sm=(w.distance_km*1000)/(w.duration_seconds/60)
            v=max(20,min(90,-4.60+0.182258*sm+0.000104*sm**2))
            u.vo2max_estimate=round(0.7*u.vo2max_estimate+0.3*v if u.vo2max_estimate else v, 1)
        await db.commit()
        # Achievements
        all_ach=(await db.execute(select(Achievement))).scalars().all()
        earned={str(r[0]) for r in (await db.execute(select(UserAchievement.achievement_id).where(UserAchievement.user_id==u.id))).all()}
        for ach in all_ach:
            if str(ach.id) in earned: continue
            earned_it=(
                (ach.key=="first_workout" and u.total_workouts>=1) or
                (ach.key=="distance_5k" and w.distance_km>=5) or
                (ach.key=="distance_10k" and w.distance_km>=10) or
                (ach.key=="distance_half_marathon" and w.distance_km>=21.1) or
                (ach.key=="distance_marathon" and w.distance_km>=42.2) or
                (ach.key=="total_100k" and u.total_distance_km>=100) or
                (ach.key=="workouts_10" and u.total_workouts>=10) or
                (ach.key=="workouts_50" and u.total_workouts>=50) or
                (ach.key=="sub_5_pace" and w.avg_pace_min_per_km and w.avg_pace_min_per_km<5)
            )
            if earned_it: db.add(UserAchievement(user_id=u.id,achievement_id=ach.id,workout_id=w.id))
        await db.commit()

@celery_app.task
def update_all_challenge_progress():
    loop = asyncio.new_event_loop(); asyncio.set_event_loop(loop)
    loop.run_until_complete(_update_all())

async def _update_all():
    from app.core.database import AsyncSessionLocal
    from app.models.models import Challenge, ChallengeParticipant
    from sqlalchemy import select
    async with AsyncSessionLocal() as db:
        now = datetime.utcnow()
        chs=(await db.execute(select(Challenge).where(Challenge.is_active==True,Challenge.ends_at>=now))).scalars().all()
        for ch in chs:
            parts=(await db.execute(select(ChallengeParticipant).where(ChallengeParticipant.challenge_id==ch.id))).scalars().all()
            for p in parts:
                await _update_progress(ch,p.user_id,db)

async def _update_progress(ch,user_id,db):
    from app.models.models import Workout, WorkoutStatus, ChallengeParticipant
    from sqlalchemy import select, and_
    filters=[Workout.user_id==user_id,Workout.status==WorkoutStatus.COMPLETED,Workout.started_at>=ch.starts_at,Workout.started_at<=ch.ends_at]
    if ch.activity_type: filters.append(Workout.activity_type==ch.activity_type)
    ws=(await db.execute(select(Workout).where(and_(*filters)))).scalars().all()
    if ch.goal_type=="distance_km": progress=sum(w.distance_km for w in ws)
    elif ch.goal_type=="duration_seconds": progress=sum(w.duration_seconds for w in ws)
    else: progress=len(ws)
    p=(await db.execute(select(ChallengeParticipant).where(ChallengeParticipant.challenge_id==ch.id,ChallengeParticipant.user_id==user_id))).scalar_one_or_none()
    if p:
        p.progress=round(progress,2)
        if progress>=ch.goal_value and not p.completed: p.completed=True; p.completed_at=datetime.utcnow()
        await db.commit()
