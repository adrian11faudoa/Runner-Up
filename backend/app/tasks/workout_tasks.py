"""
FitFlow Background Tasks (Celery)
Post-workout processing, achievements, stats updates, AI summaries
"""

from celery import Celery
from celery.schedules import crontab
from datetime import datetime
import asyncio

from app.core.config import settings

celery_app = Celery(
    "fitflow",
    broker=settings.REDIS_URL,
    backend=settings.REDIS_URL,
)

celery_app.conf.update(
    task_serializer="json",
    accept_content=["json"],
    result_serializer="json",
    timezone="UTC",
    enable_utc=True,
    task_track_started=True,
    task_acks_late=True,
    worker_prefetch_multiplier=1,
    beat_schedule={
        # Update challenge progress daily
        "update-challenge-progress": {
            "task": "app.tasks.workout_tasks.update_all_challenge_progress",
            "schedule": crontab(hour=2, minute=0),  # 2 AM UTC
        },
        # Clean up expired refresh tokens weekly
        "cleanup-expired-tokens": {
            "task": "app.tasks.auth_tasks.cleanup_expired_tokens",
            "schedule": crontab(hour=3, minute=0, day_of_week=0),  # Sunday 3 AM
        },
        # Send weekly summary emails
        "weekly-summary": {
            "task": "app.tasks.email_tasks.send_weekly_summaries",
            "schedule": crontab(hour=8, minute=0, day_of_week=1),  # Monday 8 AM
        },
    },
)


# ── Workout Post-Processing ───────────────────────────────────
@celery_app.task(bind=True, max_retries=3, default_retry_delay=60)
def process_workout_completion(self, workout_id: str, user_id: str):
    """
    Run after a workout is completed:
    1. Generate AI summary
    2. Calculate training load (TRIMP)
    3. Update user aggregate stats
    4. Check & award achievements
    5. Update challenge progress
    6. Estimate VO2max if running workout
    """
    try:
        loop = asyncio.new_event_loop()
        asyncio.set_event_loop(loop)
        loop.run_until_complete(_process_workout_async(workout_id, user_id))
    except Exception as exc:
        raise self.retry(exc=exc)


async def _process_workout_async(workout_id: str, user_id: str):
    from app.core.database import AsyncSessionLocal
    from app.models.models import Workout, User, Achievement, UserAchievement, Challenge, ActivityType
    from sqlalchemy import select, and_, func
    from app.api.v1.ai_coaching import generate_workout_summary
    from app.api.v1.challenges import _update_challenge_progress

    async with AsyncSessionLocal() as db:
        # Load workout
        w_result = await db.execute(select(Workout).where(Workout.id == workout_id))
        workout = w_result.scalar_one_or_none()
        if not workout:
            return

        # Load user
        u_result = await db.execute(select(User).where(User.id == user_id))
        user = u_result.scalar_one_or_none()
        if not user:
            return

        # ── 1. AI Summary ──────────────────────────────────────
        try:
            summary = await generate_workout_summary(workout)
            workout.ai_summary = summary
        except Exception:
            pass  # Non-critical

        # ── 2. Training Load (TRIMP) ───────────────────────────
        # TRIMP = duration_min × avg_hr_ratio × e^(b × hr_ratio)
        # Simplified: use intensity-weighted duration
        if workout.duration_seconds > 0:
            intensity = 1.0
            if workout.avg_heart_rate and user.age:
                max_hr = 220 - user.age
                hr_ratio = workout.avg_heart_rate / max_hr
                intensity = 0.64 * (2.718 ** (1.92 * hr_ratio))
            training_load = (workout.duration_seconds / 60) * intensity
            workout.training_load = round(training_load, 1)

            # Estimated recovery time (hours)
            workout.recovery_time_hours = max(12, int(training_load * 0.3))

        # ── 3. Update User Stats ───────────────────────────────
        stats_q = select(
            func.count(Workout.id).label("count"),
            func.coalesce(func.sum(Workout.distance_km), 0).label("distance"),
            func.coalesce(func.sum(Workout.duration_seconds), 0).label("duration"),
            func.coalesce(func.sum(Workout.calories), 0).label("calories"),
        ).where(
            Workout.user_id == user.id,
            Workout.status == "completed",
        )
        stats_result = await db.execute(stats_q)
        stats = stats_result.one()

        user.total_workouts = stats.count
        user.total_distance_km = float(stats.distance)
        user.total_duration_seconds = int(stats.duration)
        user.total_calories = int(stats.calories)

        # ── 4. VO2max estimate for running ────────────────────
        if workout.activity_type == ActivityType.RUNNING and workout.avg_pace_min_per_km:
            import math
            speed_m_min = (workout.distance_km * 1000) / (workout.duration_seconds / 60)
            vo2max = -4.60 + 0.182258 * speed_m_min + 0.000104 * (speed_m_min ** 2)
            vo2max = max(20, min(90, vo2max))
            # Use rolling estimate (weighted toward recent)
            if user.vo2max_estimate:
                user.vo2max_estimate = round(0.7 * user.vo2max_estimate + 0.3 * vo2max, 1)
            else:
                user.vo2max_estimate = round(vo2max, 1)

        await db.commit()

        # ── 5. Check Achievements ──────────────────────────────
        await _check_achievements(workout, user, db)

        # ── 6. Update Challenge Progress ───────────────────────
        now = datetime.utcnow()
        challenges_q = select(Challenge).where(
            Challenge.is_active == True,
            Challenge.starts_at <= now,
            Challenge.ends_at >= now,
        )
        challenges_result = await db.execute(challenges_q)
        active_challenges = challenges_result.scalars().all()

        for challenge in active_challenges:
            await _update_challenge_progress(challenge, user.id, db)


async def _check_achievements(workout, user, db):
    """Check and award achievements after a workout."""
    from app.models.models import Achievement, UserAchievement
    from sqlalchemy import select

    # Load already-earned achievement keys
    earned_q = select(UserAchievement.achievement_id).where(
        UserAchievement.user_id == user.id
    )
    earned_result = await db.execute(earned_q)
    earned_ids = {str(r[0]) for r in earned_result.all()}

    # Load all achievements
    all_q = select(Achievement)
    all_result = await db.execute(all_q)
    all_achievements = all_result.scalars().all()

    newly_earned = []
    for achievement in all_achievements:
        if str(achievement.id) in earned_ids:
            continue

        earned = False
        if achievement.key == "first_workout" and user.total_workouts >= 1:
            earned = True
        elif achievement.key == "distance_5k" and workout.distance_km >= 5:
            earned = True
        elif achievement.key == "distance_10k" and workout.distance_km >= 10:
            earned = True
        elif achievement.key == "distance_half_marathon" and workout.distance_km >= 21.1:
            earned = True
        elif achievement.key == "distance_marathon" and workout.distance_km >= 42.2:
            earned = True
        elif achievement.key == "total_100k" and user.total_distance_km >= 100:
            earned = True
        elif achievement.key == "total_1000k" and user.total_distance_km >= 1000:
            earned = True
        elif achievement.key == "workouts_10" and user.total_workouts >= 10:
            earned = True
        elif achievement.key == "workouts_50" and user.total_workouts >= 50:
            earned = True
        elif achievement.key == "workouts_100" and user.total_workouts >= 100:
            earned = True
        elif achievement.key == "sub_5_pace" and workout.avg_pace_min_per_km and workout.avg_pace_min_per_km < 5:
            earned = True
        elif achievement.key == "sub_4_pace" and workout.avg_pace_min_per_km and workout.avg_pace_min_per_km < 4:
            earned = True

        if earned:
            db.add(UserAchievement(
                user_id=user.id,
                achievement_id=achievement.id,
                workout_id=workout.id,
            ))
            newly_earned.append(achievement.key)

    if newly_earned:
        await db.commit()
        # TODO: Push notification for newly earned achievements


@celery_app.task
def update_all_challenge_progress():
    """Daily job: recalculate all active challenge progress."""
    loop = asyncio.new_event_loop()
    asyncio.set_event_loop(loop)
    loop.run_until_complete(_update_all_challenges_async())


async def _update_all_challenges_async():
    from app.core.database import AsyncSessionLocal
    from app.models.models import Challenge, ChallengeParticipant
    from sqlalchemy import select
    from app.api.v1.challenges import _update_challenge_progress

    async with AsyncSessionLocal() as db:
        now = datetime.utcnow()
        q = select(Challenge).where(
            Challenge.is_active == True,
            Challenge.ends_at >= now,
        )
        result = await db.execute(q)
        challenges = result.scalars().all()

        for challenge in challenges:
            parts_q = select(ChallengeParticipant).where(
                ChallengeParticipant.challenge_id == challenge.id
            )
            parts_result = await db.execute(parts_q)
            for participant in parts_result.scalars().all():
                await _update_challenge_progress(challenge, participant.user_id, db)
