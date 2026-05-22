"""
FitFlow Database Models
SQLAlchemy ORM models for PostgreSQL
"""

from datetime import datetime
from typing import Optional
import uuid

from sqlalchemy import (
    Column, String, Float, Integer, Boolean, DateTime, Text,
    ForeignKey, Enum, JSON, BigInteger, Index, UniqueConstraint
)
from sqlalchemy.dialects.postgresql import UUID, ARRAY
from sqlalchemy.orm import relationship, DeclarativeBase
from sqlalchemy.sql import func
import enum


class Base(DeclarativeBase):
    pass


# ─────────────────────────────────────────────
# Enums
# ─────────────────────────────────────────────
class ActivityType(str, enum.Enum):
    RUNNING = "running"
    WALKING = "walking"
    HIKING = "hiking"
    CYCLING = "cycling"
    GYM_CARDIO = "gym_cardio"
    HIIT = "hiit"
    MARTIAL_ARTS = "martial_arts"
    AEROBICS = "aerobics"


class WorkoutStatus(str, enum.Enum):
    IN_PROGRESS = "in_progress"
    COMPLETED = "completed"
    PAUSED = "paused"
    CANCELLED = "cancelled"


class SubscriptionTier(str, enum.Enum):
    FREE = "free"
    PRO_MONTHLY = "pro_monthly"
    PRO_YEARLY = "pro_yearly"


class SubscriptionStatus(str, enum.Enum):
    ACTIVE = "active"
    CANCELLED = "cancelled"
    EXPIRED = "expired"
    TRIALING = "trialing"


class SocialVisibility(str, enum.Enum):
    PUBLIC = "public"
    FOLLOWERS = "followers"
    PRIVATE = "private"


# ─────────────────────────────────────────────
# User Model
# ─────────────────────────────────────────────
class User(Base):
    __tablename__ = "users"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    email = Column(String(255), unique=True, nullable=False, index=True)
    username = Column(String(50), unique=True, nullable=True, index=True)
    hashed_password = Column(String(255), nullable=True)  # null for OAuth-only
    display_name = Column(String(100), nullable=True)
    bio = Column(Text, nullable=True)
    avatar_url = Column(String(500), nullable=True)
    
    # OAuth
    google_id = Column(String(100), unique=True, nullable=True)
    apple_id = Column(String(100), unique=True, nullable=True)
    
    # Physical stats (for calorie/VO2max calculation)
    age = Column(Integer, nullable=True)
    weight_kg = Column(Float, nullable=True)
    height_cm = Column(Float, nullable=True)
    gender = Column(String(20), nullable=True)
    
    # Settings
    units_metric = Column(Boolean, default=True)
    visibility = Column(Enum(SocialVisibility), default=SocialVisibility.PUBLIC)
    voice_coaching_enabled = Column(Boolean, default=True)
    auto_pause_enabled = Column(Boolean, default=True)
    
    # Privacy & GDPR
    gdpr_consent = Column(Boolean, default=False)
    gdpr_consent_date = Column(DateTime, nullable=True)
    ad_consent = Column(Boolean, default=False)
    analytics_consent = Column(Boolean, default=True)
    data_deleted = Column(Boolean, default=False)
    
    # Subscription
    subscription_tier = Column(Enum(SubscriptionTier), default=SubscriptionTier.FREE)
    stripe_customer_id = Column(String(100), unique=True, nullable=True)
    
    # Stats cache (updated via background task)
    total_workouts = Column(Integer, default=0)
    total_distance_km = Column(Float, default=0.0)
    total_duration_seconds = Column(Integer, default=0)
    total_calories = Column(Integer, default=0)
    vo2max_estimate = Column(Float, nullable=True)
    
    # Timestamps
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())
    last_active_at = Column(DateTime(timezone=True), nullable=True)
    is_active = Column(Boolean, default=True)
    is_verified = Column(Boolean, default=False)

    # Relationships
    workouts = relationship("Workout", back_populates="user", cascade="all, delete-orphan")
    subscriptions = relationship("Subscription", back_populates="user", cascade="all, delete-orphan")
    achievements = relationship("UserAchievement", back_populates="user", cascade="all, delete-orphan")
    refresh_tokens = relationship("RefreshToken", back_populates="user", cascade="all, delete-orphan")
    
    # Social
    following = relationship(
        "UserFollow",
        foreign_keys="UserFollow.follower_id",
        back_populates="follower",
        cascade="all, delete-orphan"
    )
    followers = relationship(
        "UserFollow",
        foreign_keys="UserFollow.followed_id",
        back_populates="followed",
        cascade="all, delete-orphan"
    )


# ─────────────────────────────────────────────
# Workout Model
# ─────────────────────────────────────────────
class Workout(Base):
    __tablename__ = "workouts"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id = Column(UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    
    # Core
    activity_type = Column(Enum(ActivityType), nullable=False)
    status = Column(Enum(WorkoutStatus), default=WorkoutStatus.IN_PROGRESS)
    title = Column(String(200), nullable=True)
    notes = Column(Text, nullable=True)
    
    # Metrics
    distance_km = Column(Float, default=0.0)
    duration_seconds = Column(Integer, default=0)
    avg_pace_min_per_km = Column(Float, nullable=True)
    avg_speed_kmh = Column(Float, nullable=True)
    max_speed_kmh = Column(Float, nullable=True)
    calories = Column(Integer, default=0)
    elevation_gain_m = Column(Float, default=0.0)
    elevation_loss_m = Column(Float, default=0.0)
    max_elevation_m = Column(Float, nullable=True)
    avg_heart_rate = Column(Integer, nullable=True)
    max_heart_rate = Column(Integer, nullable=True)
    steps = Column(Integer, nullable=True)
    avg_cadence = Column(Float, nullable=True)
    
    # GPS Track (stored as JSON array of {lat, lng, alt, time, speed, hr})
    gps_track = Column(JSON, nullable=True)
    
    # Laps
    laps = Column(JSON, nullable=True)  # [{distance, duration, pace, avg_hr}]
    
    # Route bounding box for map display
    start_lat = Column(Float, nullable=True)
    start_lng = Column(Float, nullable=True)
    end_lat = Column(Float, nullable=True)
    end_lng = Column(Float, nullable=True)
    
    # Social
    visibility = Column(Enum(SocialVisibility), default=SocialVisibility.PUBLIC)
    likes_count = Column(Integer, default=0)
    comments_count = Column(Integer, default=0)
    
    # AI enrichment
    ai_summary = Column(Text, nullable=True)
    training_load = Column(Float, nullable=True)
    recovery_time_hours = Column(Integer, nullable=True)
    
    # Sync
    device_id = Column(String(100), nullable=True)
    local_id = Column(String(100), nullable=True)  # for offline sync
    synced_at = Column(DateTime(timezone=True), nullable=True)
    
    # Timestamps
    started_at = Column(DateTime(timezone=True), nullable=False)
    ended_at = Column(DateTime(timezone=True), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())

    # Relationships
    user = relationship("User", back_populates="workouts")
    likes = relationship("WorkoutLike", back_populates="workout", cascade="all, delete-orphan")
    comments = relationship("WorkoutComment", back_populates="workout", cascade="all, delete-orphan")

    __table_args__ = (
        Index("idx_workouts_user_started", "user_id", "started_at"),
        Index("idx_workouts_activity_type", "activity_type"),
    )


# ─────────────────────────────────────────────
# Subscription Model
# ─────────────────────────────────────────────
class Subscription(Base):
    __tablename__ = "subscriptions"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id = Column(UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    
    tier = Column(Enum(SubscriptionTier), nullable=False)
    status = Column(Enum(SubscriptionStatus), default=SubscriptionStatus.ACTIVE)
    
    # Stripe
    stripe_subscription_id = Column(String(100), unique=True, nullable=True)
    stripe_price_id = Column(String(100), nullable=True)
    
    # Billing
    current_period_start = Column(DateTime(timezone=True), nullable=True)
    current_period_end = Column(DateTime(timezone=True), nullable=True)
    cancel_at_period_end = Column(Boolean, default=False)
    cancelled_at = Column(DateTime(timezone=True), nullable=True)
    
    # Trial
    trial_start = Column(DateTime(timezone=True), nullable=True)
    trial_end = Column(DateTime(timezone=True), nullable=True)
    
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())

    user = relationship("User", back_populates="subscriptions")


# ─────────────────────────────────────────────
# Social Models
# ─────────────────────────────────────────────
class UserFollow(Base):
    __tablename__ = "user_follows"

    follower_id = Column(UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    followed_id = Column(UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    follower = relationship("User", foreign_keys=[follower_id], back_populates="following")
    followed = relationship("User", foreign_keys=[followed_id], back_populates="followers")


class WorkoutLike(Base):
    __tablename__ = "workout_likes"

    user_id = Column(UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    workout_id = Column(UUID(as_uuid=True), ForeignKey("workouts.id", ondelete="CASCADE"), primary_key=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    workout = relationship("Workout", back_populates="likes")


class WorkoutComment(Base):
    __tablename__ = "workout_comments"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    workout_id = Column(UUID(as_uuid=True), ForeignKey("workouts.id", ondelete="CASCADE"), nullable=False)
    user_id = Column(UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    content = Column(Text, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    workout = relationship("Workout", back_populates="comments")


# ─────────────────────────────────────────────
# Challenges & Gamification
# ─────────────────────────────────────────────
class Challenge(Base):
    __tablename__ = "challenges"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    title = Column(String(200), nullable=False)
    description = Column(Text, nullable=True)
    activity_type = Column(Enum(ActivityType), nullable=True)  # null = any activity
    
    # Goal: distance_km, duration_seconds, workouts_count
    goal_type = Column(String(50), nullable=False)
    goal_value = Column(Float, nullable=False)
    
    starts_at = Column(DateTime(timezone=True), nullable=False)
    ends_at = Column(DateTime(timezone=True), nullable=False)
    is_active = Column(Boolean, default=True)
    
    badge_icon = Column(String(100), nullable=True)
    badge_color = Column(String(20), nullable=True)
    
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    participants = relationship("ChallengeParticipant", back_populates="challenge")


class ChallengeParticipant(Base):
    __tablename__ = "challenge_participants"

    challenge_id = Column(UUID(as_uuid=True), ForeignKey("challenges.id", ondelete="CASCADE"), primary_key=True)
    user_id = Column(UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    progress = Column(Float, default=0.0)
    completed = Column(Boolean, default=False)
    completed_at = Column(DateTime(timezone=True), nullable=True)
    joined_at = Column(DateTime(timezone=True), server_default=func.now())

    challenge = relationship("Challenge", back_populates="participants")


class Achievement(Base):
    __tablename__ = "achievements"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    key = Column(String(100), unique=True, nullable=False)  # e.g., "first_run", "marathon_distance"
    title = Column(String(200), nullable=False)
    description = Column(Text, nullable=True)
    icon = Column(String(100), nullable=True)
    category = Column(String(50), nullable=True)


class UserAchievement(Base):
    __tablename__ = "user_achievements"

    user_id = Column(UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    achievement_id = Column(UUID(as_uuid=True), ForeignKey("achievements.id"), primary_key=True)
    earned_at = Column(DateTime(timezone=True), server_default=func.now())
    workout_id = Column(UUID(as_uuid=True), ForeignKey("workouts.id"), nullable=True)

    user = relationship("User", back_populates="achievements")


# ─────────────────────────────────────────────
# Training Plans (AI-generated)
# ─────────────────────────────────────────────
class TrainingPlan(Base):
    __tablename__ = "training_plans"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id = Column(UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    title = Column(String(200), nullable=False)
    goal = Column(String(200), nullable=True)
    weeks = Column(Integer, nullable=False)
    plan_data = Column(JSON, nullable=False)  # weekly plan structure
    is_active = Column(Boolean, default=True)
    ai_generated = Column(Boolean, default=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


# ─────────────────────────────────────────────
# Auth Tokens
# ─────────────────────────────────────────────
class RefreshToken(Base):
    __tablename__ = "refresh_tokens"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id = Column(UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    token_hash = Column(String(255), unique=True, nullable=False)
    device_id = Column(String(100), nullable=True)
    expires_at = Column(DateTime(timezone=True), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    revoked = Column(Boolean, default=False)

    user = relationship("User", back_populates="refresh_tokens")


# ─────────────────────────────────────────────
# Sync Queue (offline-first)
# ─────────────────────────────────────────────
class SyncQueue(Base):
    __tablename__ = "sync_queue"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id = Column(UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    device_id = Column(String(100), nullable=False)
    entity_type = Column(String(50), nullable=False)  # "workout", "profile", etc.
    entity_id = Column(String(100), nullable=False)
    operation = Column(String(20), nullable=False)  # "create", "update", "delete"
    payload = Column(JSON, nullable=True)
    synced = Column(Boolean, default=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    synced_at = Column(DateTime(timezone=True), nullable=True)
