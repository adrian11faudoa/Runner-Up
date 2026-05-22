"""
FitFlow Challenges API
Challenges, leaderboards, achievements
"""

from datetime import datetime
from typing import Optional
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, desc, func, and_
from pydantic import BaseModel

from app.core.database import get_db
from app.core.security import get_current_user
from app.models.models import (
    User, Challenge, ChallengeParticipant, Achievement,
    UserAchievement, Workout, WorkoutStatus
)

router = APIRouter()


# ── List Active Challenges ─────────────────────────────────────
@router.get("")
async def list_challenges(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    now = datetime.utcnow()
    result = await db.execute(
        select(Challenge)
        .where(Challenge.is_active == True, Challenge.ends_at > now)
        .order_by(Challenge.ends_at)
    )
    challenges = result.scalars().all()

    # Get user participation status
    user_parts_q = select(ChallengeParticipant).where(
        ChallengeParticipant.user_id == current_user.id
    )
    parts_result = await db.execute(user_parts_q)
    user_parts = {str(p.challenge_id): p for p in parts_result.scalars().all()}

    return [
        {
            "id": str(c.id),
            "title": c.title,
            "description": c.description,
            "activity_type": c.activity_type,
            "goal_type": c.goal_type,
            "goal_value": c.goal_value,
            "starts_at": c.starts_at.isoformat(),
            "ends_at": c.ends_at.isoformat(),
            "badge_icon": c.badge_icon,
            "badge_color": c.badge_color,
            "days_left": max(0, (c.ends_at - now).days),
            "joined": str(c.id) in user_parts,
            "progress": user_parts[str(c.id)].progress if str(c.id) in user_parts else 0,
            "completed": user_parts[str(c.id)].completed if str(c.id) in user_parts else False,
        }
        for c in challenges
    ]


# ── Join Challenge ────────────────────────────────────────────
@router.post("/{challenge_id}/join")
async def join_challenge(
    challenge_id: UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(select(Challenge).where(Challenge.id == challenge_id))
    challenge = result.scalar_one_or_none()
    if not challenge or not challenge.is_active:
        raise HTTPException(404, "Challenge not found")
    if challenge.ends_at < datetime.utcnow():
        raise HTTPException(400, "Challenge has ended")

    existing = await db.execute(
        select(ChallengeParticipant).where(
            ChallengeParticipant.challenge_id == challenge_id,
            ChallengeParticipant.user_id == current_user.id,
        )
    )
    if existing.scalar_one_or_none():
        raise HTTPException(409, "Already joined this challenge")

    participant = ChallengeParticipant(
        challenge_id=challenge_id,
        user_id=current_user.id,
        progress=0,
    )
    db.add(participant)
    await db.commit()

    # Calculate initial progress from existing workouts
    await _update_challenge_progress(challenge, current_user.id, db)

    return {"joined": True, "challenge_id": str(challenge_id)}


# ── Leave Challenge ───────────────────────────────────────────
@router.delete("/{challenge_id}/leave", status_code=204)
async def leave_challenge(
    challenge_id: UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(
        select(ChallengeParticipant).where(
            ChallengeParticipant.challenge_id == challenge_id,
            ChallengeParticipant.user_id == current_user.id,
        )
    )
    participant = result.scalar_one_or_none()
    if not participant:
        raise HTTPException(404, "Not participating in this challenge")

    await db.delete(participant)
    await db.commit()


# ── Challenge Leaderboard ─────────────────────────────────────
@router.get("/{challenge_id}/leaderboard")
async def get_leaderboard(
    challenge_id: UUID,
    limit: int = Query(50, le=100),
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(select(Challenge).where(Challenge.id == challenge_id))
    challenge = result.scalar_one_or_none()
    if not challenge:
        raise HTTPException(404, "Challenge not found")

    q = (
        select(ChallengeParticipant, User)
        .join(User, ChallengeParticipant.user_id == User.id)
        .where(ChallengeParticipant.challenge_id == challenge_id)
        .order_by(desc(ChallengeParticipant.progress))
        .limit(limit)
    )
    result = await db.execute(q)
    rows = result.all()

    entries = []
    for rank, (p, u) in enumerate(rows, 1):
        entries.append({
            "rank": rank,
            "user": {
                "id": str(u.id),
                "display_name": u.display_name,
                "avatar_url": u.avatar_url,
            },
            "progress": p.progress,
            "progress_pct": min(100, round(p.progress / challenge.goal_value * 100, 1)),
            "completed": p.completed,
            "is_current_user": u.id == current_user.id,
        })

    # Find current user rank if not in top N
    user_rank = next((e for e in entries if e["is_current_user"]), None)
    if not user_rank:
        user_part_q = select(ChallengeParticipant).where(
            ChallengeParticipant.challenge_id == challenge_id,
            ChallengeParticipant.user_id == current_user.id,
        )
        user_part_r = await db.execute(user_part_q)
        user_part = user_part_r.scalar_one_or_none()

        if user_part:
            better_count_q = select(func.count()).where(
                ChallengeParticipant.challenge_id == challenge_id,
                ChallengeParticipant.progress > user_part.progress,
            )
            better_r = await db.execute(better_count_q)
            user_actual_rank = better_r.scalar() + 1

            user_rank = {
                "rank": user_actual_rank,
                "user": {
                    "id": str(current_user.id),
                    "display_name": current_user.display_name,
                    "avatar_url": current_user.avatar_url,
                },
                "progress": user_part.progress,
                "progress_pct": min(100, round(user_part.progress / challenge.goal_value * 100, 1)),
                "completed": user_part.completed,
                "is_current_user": True,
            }

    return {
        "challenge": {
            "id": str(challenge.id),
            "title": challenge.title,
            "goal_type": challenge.goal_type,
            "goal_value": challenge.goal_value,
            "ends_at": challenge.ends_at.isoformat(),
        },
        "leaderboard": entries,
        "current_user_entry": user_rank,
        "total_participants": len(entries),
    }


# ── Achievements ──────────────────────────────────────────────
@router.get("/achievements/all")
async def get_all_achievements(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    all_result = await db.execute(select(Achievement))
    all_achievements = all_result.scalars().all()

    earned_result = await db.execute(
        select(UserAchievement).where(UserAchievement.user_id == current_user.id)
    )
    earned = {str(ua.achievement_id): ua for ua in earned_result.scalars().all()}

    return [
        {
            "id": str(a.id),
            "key": a.key,
            "title": a.title,
            "description": a.description,
            "icon": a.icon,
            "category": a.category,
            "earned": str(a.id) in earned,
            "earned_at": earned[str(a.id)].earned_at.isoformat() if str(a.id) in earned else None,
        }
        for a in all_achievements
    ]


# ── Internal: Update Challenge Progress ───────────────────────
async def _update_challenge_progress(
    challenge: Challenge, user_id: UUID, db: AsyncSession
):
    """Recalculate user progress for a challenge based on their workouts."""
    filters = [
        Workout.user_id == user_id,
        Workout.status == WorkoutStatus.COMPLETED,
        Workout.started_at >= challenge.starts_at,
        Workout.started_at <= challenge.ends_at,
    ]
    if challenge.activity_type:
        filters.append(Workout.activity_type == challenge.activity_type)

    q = select(Workout).where(and_(*filters))
    result = await db.execute(q)
    workouts = result.scalars().all()

    if challenge.goal_type == "distance_km":
        progress = sum(w.distance_km for w in workouts)
    elif challenge.goal_type == "duration_seconds":
        progress = sum(w.duration_seconds for w in workouts)
    elif challenge.goal_type == "workouts_count":
        progress = len(workouts)
    else:
        progress = 0

    part_result = await db.execute(
        select(ChallengeParticipant).where(
            ChallengeParticipant.challenge_id == challenge.id,
            ChallengeParticipant.user_id == user_id,
        )
    )
    participant = part_result.scalar_one_or_none()
    if participant:
        participant.progress = round(progress, 2)
        if progress >= challenge.goal_value and not participant.completed:
            participant.completed = True
            participant.completed_at = datetime.utcnow()
        await db.commit()
