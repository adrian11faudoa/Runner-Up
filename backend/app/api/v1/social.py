"""
FitFlow Social API
Follow/unfollow, feed, comments, public profiles
"""

from datetime import datetime
from typing import Optional, List
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, and_, desc, func
from pydantic import BaseModel

from app.core.database import get_db
from app.core.security import get_current_user
from app.models.models import (
    User, Workout, UserFollow, WorkoutComment,
    WorkoutStatus, SocialVisibility
)

router = APIRouter()


class CommentCreate(BaseModel):
    content: str


# ── Social Feed ───────────────────────────────────────────────
@router.get("/feed")
async def get_feed(
    limit: int = Query(20, le=50),
    offset: int = 0,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    # Get IDs of users we follow
    follows_q = select(UserFollow.followed_id).where(
        UserFollow.follower_id == current_user.id
    )
    follows_result = await db.execute(follows_q)
    following_ids = [r[0] for r in follows_result.all()]
    following_ids.append(current_user.id)  # Include own workouts

    q = (
        select(Workout, User)
        .join(User, Workout.user_id == User.id)
        .where(
            Workout.user_id.in_(following_ids),
            Workout.status == WorkoutStatus.COMPLETED,
            Workout.visibility.in_([SocialVisibility.PUBLIC, SocialVisibility.FOLLOWERS]),
        )
        .order_by(desc(Workout.started_at))
        .limit(limit)
        .offset(offset)
    )
    result = await db.execute(q)
    rows = result.all()

    return [
        {
            "workout": {
                "id": str(w.id),
                "activity_type": w.activity_type,
                "title": w.title,
                "distance_km": w.distance_km,
                "duration_seconds": w.duration_seconds,
                "avg_pace_min_per_km": w.avg_pace_min_per_km,
                "calories": w.calories,
                "elevation_gain_m": w.elevation_gain_m,
                "started_at": w.started_at.isoformat(),
                "likes_count": w.likes_count,
                "comments_count": w.comments_count,
                "start_lat": w.start_lat,
                "start_lng": w.start_lng,
                "ai_summary": w.ai_summary,
            },
            "user": {
                "id": str(u.id),
                "display_name": u.display_name,
                "username": u.username,
                "avatar_url": u.avatar_url,
            },
            "is_own": w.user_id == current_user.id,
        }
        for w, u in rows
    ]


# ── Public Profile ─────────────────────────────────────────────
@router.get("/users/{user_id}/profile")
async def get_public_profile(
    user_id: UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if not user or not user.is_active:
        raise HTTPException(404, "User not found")
    if user.data_deleted:
        raise HTTPException(404, "User not found")

    # Check if current user follows this person
    follow_result = await db.execute(
        select(UserFollow).where(
            UserFollow.follower_id == current_user.id,
            UserFollow.followed_id == user_id,
        )
    )
    is_following = follow_result.scalar_one_or_none() is not None

    # Follower/following counts
    followers_count_q = select(func.count()).where(UserFollow.followed_id == user_id)
    following_count_q = select(func.count()).where(UserFollow.follower_id == user_id)
    followers_r = await db.execute(followers_count_q)
    following_r = await db.execute(following_count_q)

    # Recent public workouts
    workouts_q = (
        select(Workout)
        .where(
            Workout.user_id == user_id,
            Workout.status == WorkoutStatus.COMPLETED,
            Workout.visibility == SocialVisibility.PUBLIC
            if user_id != current_user.id
            else Workout.status == WorkoutStatus.COMPLETED,
        )
        .order_by(desc(Workout.started_at))
        .limit(6)
    )
    workouts_result = await db.execute(workouts_q)
    workouts = workouts_result.scalars().all()

    return {
        "id": str(user.id),
        "display_name": user.display_name,
        "username": user.username,
        "bio": user.bio,
        "avatar_url": user.avatar_url,
        "is_following": is_following,
        "followers_count": followers_r.scalar(),
        "following_count": following_r.scalar(),
        "stats": {
            "total_workouts": user.total_workouts,
            "total_distance_km": round(user.total_distance_km, 1),
            "total_calories": user.total_calories,
            "vo2max": user.vo2max_estimate,
        },
        "recent_workouts": [
            {
                "id": str(w.id),
                "activity_type": w.activity_type,
                "distance_km": w.distance_km,
                "duration_seconds": w.duration_seconds,
                "started_at": w.started_at.isoformat(),
                "likes_count": w.likes_count,
            }
            for w in workouts
        ],
    }


# ── Follow / Unfollow ─────────────────────────────────────────
@router.post("/users/{user_id}/follow")
async def toggle_follow(
    user_id: UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    if user_id == current_user.id:
        raise HTTPException(400, "Cannot follow yourself")

    result = await db.execute(select(User).where(User.id == user_id))
    target = result.scalar_one_or_none()
    if not target:
        raise HTTPException(404, "User not found")

    follow_result = await db.execute(
        select(UserFollow).where(
            UserFollow.follower_id == current_user.id,
            UserFollow.followed_id == user_id,
        )
    )
    existing = follow_result.scalar_one_or_none()

    if existing:
        await db.delete(existing)
        await db.commit()
        return {"following": False}
    else:
        db.add(UserFollow(follower_id=current_user.id, followed_id=user_id))
        await db.commit()
        return {"following": True}


# ── Comments ──────────────────────────────────────────────────
@router.get("/workouts/{workout_id}/comments")
async def get_comments(
    workout_id: UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    q = (
        select(WorkoutComment, User)
        .join(User, WorkoutComment.user_id == User.id)
        .where(WorkoutComment.workout_id == workout_id)
        .order_by(WorkoutComment.created_at)
    )
    result = await db.execute(q)
    rows = result.all()

    return [
        {
            "id": str(c.id),
            "content": c.content,
            "created_at": c.created_at.isoformat(),
            "user": {
                "id": str(u.id),
                "display_name": u.display_name,
                "avatar_url": u.avatar_url,
            },
            "is_own": c.user_id == current_user.id,
        }
        for c, u in rows
    ]


@router.post("/workouts/{workout_id}/comments", status_code=201)
async def add_comment(
    workout_id: UUID,
    payload: CommentCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    if not payload.content.strip():
        raise HTTPException(400, "Comment cannot be empty")
    if len(payload.content) > 500:
        raise HTTPException(400, "Comment too long (max 500 characters)")

    result = await db.execute(select(Workout).where(Workout.id == workout_id))
    workout = result.scalar_one_or_none()
    if not workout:
        raise HTTPException(404, "Workout not found")

    comment = WorkoutComment(
        workout_id=workout_id,
        user_id=current_user.id,
        content=payload.content.strip(),
    )
    db.add(comment)
    workout.comments_count += 1
    await db.commit()
    await db.refresh(comment)

    return {
        "id": str(comment.id),
        "content": comment.content,
        "created_at": comment.created_at.isoformat(),
        "user": {
            "id": str(current_user.id),
            "display_name": current_user.display_name,
            "avatar_url": current_user.avatar_url,
        },
    }


@router.delete("/workouts/{workout_id}/comments/{comment_id}", status_code=204)
async def delete_comment(
    workout_id: UUID,
    comment_id: UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(
        select(WorkoutComment).where(
            WorkoutComment.id == comment_id,
            WorkoutComment.workout_id == workout_id,
        )
    )
    comment = result.scalar_one_or_none()
    if not comment:
        raise HTTPException(404, "Comment not found")
    if comment.user_id != current_user.id:
        raise HTTPException(403, "Not your comment")

    result2 = await db.execute(select(Workout).where(Workout.id == workout_id))
    workout = result2.scalar_one_or_none()
    if workout:
        workout.comments_count = max(0, workout.comments_count - 1)

    await db.delete(comment)
    await db.commit()


# ── Search Users ──────────────────────────────────────────────
@router.get("/search")
async def search_users(
    q: str = Query(..., min_length=2),
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(
        select(User).where(
            and_(
                User.is_active == True,
                User.data_deleted == False,
                (User.display_name.ilike(f"%{q}%")) | (User.username.ilike(f"%{q}%")),
            )
        ).limit(20)
    )
    users = result.scalars().all()

    return [
        {
            "id": str(u.id),
            "display_name": u.display_name,
            "username": u.username,
            "avatar_url": u.avatar_url,
            "total_workouts": u.total_workouts,
        }
        for u in users
        if u.id != current_user.id
    ]
