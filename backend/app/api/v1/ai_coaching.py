"""
FitFlow AI Coaching API
GPT-powered workout recommendations, training plans, pacing advice
"""

from datetime import datetime, timedelta
from typing import Optional, List
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, desc
from pydantic import BaseModel
import openai
import json

from app.core.config import settings
from app.core.database import get_db
from app.core.security import get_current_user
from app.models.models import User, Workout, TrainingPlan, SubscriptionTier, WorkoutStatus, ActivityType

router = APIRouter()
client = openai.AsyncOpenAI(api_key=settings.OPENAI_API_KEY)


# ─────────────────────────────────────────────
# Schemas
# ─────────────────────────────────────────────
class RecommendationRequest(BaseModel):
    goal: Optional[str] = None
    available_days: int = 4
    preferred_activities: Optional[List[ActivityType]] = None


class TrainingPlanRequest(BaseModel):
    goal: str  # e.g., "5K in under 25 minutes", "lose weight", "run a marathon"
    weeks: int = 8
    activity_type: ActivityType = ActivityType.RUNNING
    current_fitness_level: str = "beginner"  # beginner, intermediate, advanced


class PacingRequest(BaseModel):
    target_distance_km: float
    goal_time_seconds: Optional[int] = None
    recent_workout_id: Optional[str] = None


def _require_premium(user: User):
    if user.subscription_tier == SubscriptionTier.FREE:
        raise HTTPException(
            403,
            detail={
                "error": "premium_required",
                "message": "AI coaching requires a Pro subscription",
                "upgrade_url": "/subscription",
            }
        )


async def _get_recent_workout_summary(user_id, db: AsyncSession) -> str:
    q = select(Workout).where(
        Workout.user_id == user_id,
        Workout.status == WorkoutStatus.COMPLETED,
    ).order_by(desc(Workout.started_at)).limit(10)
    result = await db.execute(q)
    workouts = result.scalars().all()

    if not workouts:
        return "No recent workouts recorded."

    lines = []
    for w in workouts:
        lines.append(
            f"- {w.activity_type.value} on {w.started_at.date()}: "
            f"{w.distance_km:.1f}km in {w.duration_seconds // 60}min, "
            f"{'pace ' + str(round(w.avg_pace_min_per_km, 1)) + ' min/km' if w.avg_pace_min_per_km else ''}"
        )
    return "\n".join(lines)


# ─────────────────────────────────────────────
# Workout Recommendations
# ─────────────────────────────────────────────
@router.post("/recommendations")
async def get_recommendations(
    payload: RecommendationRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    _require_premium(current_user)

    workout_history = await _get_recent_workout_summary(current_user.id, db)

    user_context = f"""
User profile:
- Age: {current_user.age or 'unknown'}
- Weight: {current_user.weight_kg or 'unknown'}kg
- VO2max estimate: {current_user.vo2max_estimate or 'unknown'}
- Total workouts: {current_user.total_workouts}
- Preferred activities: {', '.join(a.value for a in payload.preferred_activities) if payload.preferred_activities else 'any'}
- Goal: {payload.goal or 'general fitness'}
- Available training days per week: {payload.available_days}

Recent workout history:
{workout_history}
    """.strip()

    response = await client.chat.completions.create(
        model="gpt-4o-mini",
        messages=[
            {
                "role": "system",
                "content": (
                    "You are FitFlow AI Coach, an expert fitness coach. "
                    "Provide specific, actionable workout recommendations based on the user's data. "
                    "Respond ONLY with valid JSON matching this schema: "
                    '{"recommendations": [{"title": str, "activity_type": str, "description": str, '
                    '"duration_minutes": int, "intensity": str, "estimated_calories": int, '
                    '"tips": [str]}], "weekly_overview": str, "recovery_advice": str}'
                )
            },
            {"role": "user", "content": user_context}
        ],
        temperature=0.7,
        max_tokens=1000,
    )

    try:
        data = json.loads(response.choices[0].message.content)
    except json.JSONDecodeError:
        data = {"recommendations": [], "error": "Could not parse AI response"}

    return data


# ─────────────────────────────────────────────
# AI Training Plan Generator
# ─────────────────────────────────────────────
@router.post("/training-plan")
async def generate_training_plan(
    payload: TrainingPlanRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    _require_premium(current_user)

    prompt = f"""
Create a {payload.weeks}-week {payload.activity_type.value} training plan for a {payload.current_fitness_level} athlete with this goal: "{payload.goal}".

Respond ONLY with valid JSON:
{{
  "title": "Plan title",
  "description": "Brief overview",
  "goal": "{payload.goal}",
  "weeks": {payload.weeks},
  "schedule": [
    {{
      "week": 1,
      "theme": "Base Building",
      "days": [
        {{
          "day": "Monday",
          "workout": {{
            "type": "easy_run",
            "title": "Easy Recovery Run",
            "duration_minutes": 30,
            "distance_km": 4,
            "intensity": "easy",
            "description": "Keep heart rate below 75% max. Conversational pace.",
            "rpe_target": 4
          }}
        }},
        {{"day": "Tuesday", "workout": null}},
        ...
      ]
    }}
  ],
  "tips": ["tip1", "tip2"],
  "expected_outcome": "What user will achieve"
}}
    """.strip()

    response = await client.chat.completions.create(
        model="gpt-4o-mini",
        messages=[
            {"role": "system", "content": "You are an expert running/fitness coach. Return only valid JSON."},
            {"role": "user", "content": prompt}
        ],
        temperature=0.5,
        max_tokens=2000,
    )

    try:
        plan_data = json.loads(response.choices[0].message.content)
    except json.JSONDecodeError:
        raise HTTPException(500, "Failed to generate training plan")

    # Save to DB
    plan = TrainingPlan(
        user_id=current_user.id,
        title=plan_data.get("title", payload.goal),
        goal=payload.goal,
        weeks=payload.weeks,
        plan_data=plan_data,
        is_active=True,
        ai_generated=True,
    )
    db.add(plan)
    await db.commit()
    await db.refresh(plan)

    plan_data["plan_id"] = str(plan.id)
    return plan_data


# ─────────────────────────────────────────────
# Pacing Advice
# ─────────────────────────────────────────────
@router.post("/pacing-advice")
async def get_pacing_advice(
    payload: PacingRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    _require_premium(current_user)

    workout_summary = await _get_recent_workout_summary(current_user.id, db)

    goal_str = ""
    if payload.goal_time_seconds:
        mins = payload.goal_time_seconds // 60
        secs = payload.goal_time_seconds % 60
        goal_str = f" with a goal time of {mins}:{secs:02d}"

    prompt = f"""
A runner wants to run {payload.target_distance_km}km{goal_str}.

Their recent training:
{workout_summary}

Provide pacing advice in JSON:
{{
  "recommended_pace_min_per_km": float,
  "split_times": [{{"km": int, "split_time": "MM:SS", "cumulative_time": "MM:SS"}}],
  "strategy": "positive/negative/even split",
  "strategy_description": str,
  "effort_zones": [{{"km_range": "0-3", "effort": "easy", "percent_max_hr": int}}],
  "key_tips": [str],
  "estimated_finish_time": "HH:MM:SS",
  "warnings": [str]
}}
    """.strip()

    response = await client.chat.completions.create(
        model="gpt-4o-mini",
        messages=[
            {"role": "system", "content": "You are an expert running coach. Return only valid JSON."},
            {"role": "user", "content": prompt}
        ],
        temperature=0.3,
        max_tokens=800,
    )

    try:
        return json.loads(response.choices[0].message.content)
    except json.JSONDecodeError:
        raise HTTPException(500, "Failed to generate pacing advice")


# ─────────────────────────────────────────────
# Post-Workout AI Summary (called by background task)
# ─────────────────────────────────────────────
async def generate_workout_summary(workout: Workout) -> str:
    prompt = f"""
Write a brief, motivating 2-sentence summary for this workout:
- Activity: {workout.activity_type.value}
- Distance: {workout.distance_km:.2f}km
- Duration: {workout.duration_seconds // 60} minutes
- Avg pace: {workout.avg_pace_min_per_km:.1f} min/km
- Calories: {workout.calories}
- Elevation gain: {workout.elevation_gain_m:.0f}m

Be encouraging and specific. Do not use markdown.
    """.strip()

    try:
        response = await client.chat.completions.create(
            model="gpt-4o-mini",
            messages=[{"role": "user", "content": prompt}],
            temperature=0.8,
            max_tokens=100,
        )
        return response.choices[0].message.content.strip()
    except Exception:
        return f"Great {workout.activity_type.value}! You covered {workout.distance_km:.1f}km in {workout.duration_seconds // 60} minutes."


# ─────────────────────────────────────────────
# Fatigue & Recovery Estimation
# ─────────────────────────────────────────────
@router.get("/fatigue")
async def get_fatigue_estimate(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    _require_premium(current_user)

    # Get last 7 days of workouts
    seven_days_ago = datetime.utcnow() - timedelta(days=7)
    q = select(Workout).where(
        Workout.user_id == current_user.id,
        Workout.status == WorkoutStatus.COMPLETED,
        Workout.started_at >= seven_days_ago,
    ).order_by(desc(Workout.started_at))

    result = await db.execute(q)
    recent = result.scalars().all()

    total_load = sum(w.training_load or 0 for w in recent)
    total_duration = sum(w.duration_seconds for w in recent)

    # Simple fatigue model
    if total_load > 500 or total_duration > 18000:  # >5 hours/week
        fatigue_level = "high"
        recommendation = "Take a rest day or do very light activity. Your body needs recovery."
        ready_to_train = False
    elif total_load > 300 or total_duration > 10800:  # >3 hours/week
        fatigue_level = "moderate"
        recommendation = "You're training well. Consider an easy workout or cross-training today."
        ready_to_train = True
    else:
        fatigue_level = "low"
        recommendation = "You're fresh and ready to train hard today!"
        ready_to_train = True

    return {
        "fatigue_level": fatigue_level,
        "ready_to_train": ready_to_train,
        "recommendation": recommendation,
        "weekly_load": total_load,
        "weekly_duration_hours": round(total_duration / 3600, 1),
        "workouts_this_week": len(recent),
    }
